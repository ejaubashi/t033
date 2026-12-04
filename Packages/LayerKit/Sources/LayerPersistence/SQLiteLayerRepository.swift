import Foundation
import LayerCore

public actor SQLiteLayerRepository: LayerRepository {
  private let database: SQLiteConnection
  private let encoder = JSONEncoder()
  private let decoder = JSONDecoder()

  public init(url: URL) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let connection = try SQLiteConnection(url: url)
    try connection.transaction {
      let version = Int(try connection.rows("PRAGMA user_version").first?.first ?? "0") ?? 0
      guard version <= 1 else { throw LayerError.storageUnavailable }
      if version == 0 {
        let statements = [
          "CREATE TABLE captures (id TEXT PRIMARY KEY, created_at TEXT NOT NULL, data TEXT NOT NULL)",
          "CREATE TABLE processed (capture_id TEXT PRIMARY KEY REFERENCES captures(id) ON DELETE CASCADE, data TEXT NOT NULL)",
          "CREATE TABLE entities (id TEXT PRIMARY KEY, capture_id TEXT NOT NULL REFERENCES captures(id) ON DELETE CASCADE, kind TEXT NOT NULL, data TEXT NOT NULL)",
          "CREATE INDEX entities_kind ON entities(kind)",
          "CREATE TABLE relationships (id TEXT PRIMARY KEY, from_id TEXT NOT NULL REFERENCES entities(id) ON DELETE CASCADE, to_id TEXT NOT NULL REFERENCES entities(id) ON DELETE CASCADE, data TEXT NOT NULL)",
          "CREATE TABLE actions (id TEXT PRIMARY KEY, capture_id TEXT NOT NULL REFERENCES captures(id) ON DELETE CASCADE, data TEXT NOT NULL)",
          "CREATE INDEX actions_capture ON actions(capture_id)",
          "CREATE TABLE executions (action_id TEXT PRIMARY KEY REFERENCES actions(id) ON DELETE CASCADE, data TEXT NOT NULL)",
          "CREATE TABLE jobs (capture_id TEXT PRIMARY KEY REFERENCES captures(id) ON DELETE CASCADE, data TEXT NOT NULL)",
          "CREATE TABLE workspaces (id TEXT PRIMARY KEY, data TEXT NOT NULL)",
          "CREATE TABLE workspace_items (workspace_id TEXT REFERENCES workspaces(id) ON DELETE CASCADE, capture_id TEXT REFERENCES captures(id) ON DELETE CASCADE, PRIMARY KEY(workspace_id, capture_id))",
          "CREATE TABLE audit (id TEXT PRIMARY KEY, capture_id TEXT REFERENCES captures(id) ON DELETE CASCADE, data TEXT NOT NULL)",
          "CREATE INDEX captures_created ON captures(created_at DESC)",
          "PRAGMA user_version = 1",
        ]
        for sql in statements { try connection.execute(sql) }
      }
    }
    database = connection
  }

  public func capture(_ item: CapturedItem) throws {
    try database.transaction {
      try database.execute(
        "INSERT INTO captures VALUES (?, ?, ?)",
        [
          .text(item.id.uuidString),
          .text(ISO8601DateFormatter().string(from: item.metadata.createdAt)),
          .text(try encode(item)),
        ])
      try saveJob(ProcessingJob(capturedItemID: item.id, now: item.metadata.createdAt))
      try audit("capture.saved", subjectID: item.id, captureID: item.id)
    }
  }

  public func captures() throws -> [CaptureRecord] {
    try database.rows("SELECT id FROM captures ORDER BY created_at DESC, id DESC").compactMap {
      guard let id = UUID(uuidString: $0[0]) else { throw LayerError.storageUnavailable }
      return try record(id: id)
    }
  }

  public func record(id: UUID) throws -> CaptureRecord? {
    guard let item: CapturedItem = try load("SELECT data FROM captures WHERE id = ?", id) else {
      return nil
    }
    var record = CaptureRecord(item: item)
    record.processed = try load("SELECT data FROM processed WHERE capture_id = ?", id)
    record.actions = try decodeRows(
      "SELECT data FROM actions WHERE capture_id = ? ORDER BY rowid", [.text(id.uuidString)])
    record.executions = try decodeRows(
      "SELECT executions.data FROM executions JOIN actions ON actions.id = executions.action_id WHERE actions.capture_id = ?",
      [.text(id.uuidString)])
    if let job: ProcessingJob = try load("SELECT data FROM jobs WHERE capture_id = ?", id) {
      record.job = job
    }
    return record
  }

  public func beginProcessing(id: UUID) throws -> Bool {
    try database.transaction {
      guard var record = try record(id: id) else { throw LayerError.notFound }
      guard [.captured, .failed].contains(record.item.status) else { return false }
      record.item.status = .processing
      record.job.status = .processing
      record.job.attempts += 1
      record.job.modifiedAt = Date()
      try saveItem(record.item)
      try saveJob(record.job)
      return true
    }
  }

  public func completeProcessing(id: UUID, interpretation: Interpretation) throws {
    try database.transaction {
      guard var record = try record(id: id) else { throw LayerError.notFound }
      guard record.item.status == .processing, interpretation.content.capturedItemID == id else {
        throw LayerError.invalidInterpretation
      }
      try database.execute(
        "INSERT OR REPLACE INTO processed VALUES (?, ?)",
        [.text(id.uuidString), .text(try encode(interpretation.content))])
      try replaceEntities(interpretation.content.entities, captureID: id)
      for action in interpretation.actions {
        try database.execute(
          "INSERT INTO actions VALUES (?, ?, ?)",
          [.text(action.id.uuidString), .text(id.uuidString), .text(try encode(action))])
      }
      record.item.status = .needsReview
      record.job.status = .completed
      record.job.modifiedAt = Date()
      try saveItem(record.item)
      try saveJob(record.job)
      try audit("processing.completed", subjectID: id, captureID: id)
    }
  }

  public func failProcessing(id: UUID) throws {
    try database.transaction {
      guard var record = try record(id: id), record.item.status == .processing else { return }
      record.item.status = .failed
      record.job.status = .failed
      record.job.modifiedAt = Date()
      try saveItem(record.item)
      try saveJob(record.job)
      try audit("processing.failed", subjectID: id, captureID: id)
    }
  }

  /// Called once on main-app launch. Extensions only ingest and never execute actions.
  public func recoverInterruptedWork() throws {
    try database.transaction {
      for var record in try captures() {
        if record.item.status == .processing {
          record.item.status = .captured
          record.job.status = .queued
          record.job.modifiedAt = Date()
          try saveItem(record.item)
          try saveJob(record.job)
        }
        for execution in record.executions where execution.status == .executing {
          try markFailure(
            actionID: execution.actionID,
            message: "Execution was interrupted. Check Calendar before taking further action.",
            retryAllowed: false)
        }
      }
    }
  }

  public func review(id: UUID, summary: String, entities: [ExtractedEntity], confirmIntent: Bool)
    throws
  {
    guard !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, summary.count <= 1_000
    else {
      throw LayerError.invalidInterpretation
    }
    try database.transaction {
      guard var record = try record(id: id), var processed = record.processed else {
        throw LayerError.notFound
      }
      let previousContext = PlanContext(processed)
      guard Set(entities.map(\.id)) == Set(processed.entities.map(\.id)),
        entities.allSatisfy({
          !$0.value.isEmpty && $0.value.count <= 500 && $0.provenance.capturedItemID == id
        })
      else {
        throw LayerError.invalidInterpretation
      }
      processed.summary = summary
      processed.entities = entities.map {
        var entity = $0
        entity.confirmation = .userConfirmed
        entity.metadata.modifiedAt = Date()
        return entity
      }
      processed.intent.confirmation = confirmIntent ? .userConfirmed : .inferred
      processed.intent.metadata.modifiedAt = Date()
      if confirmIntent {
        processed.clarification.removeAll {
          $0 == "The intention is inferred. Confirm it during review."
        }
      }
      processed.reviewedAt = Date()
      processed.metadata.modifiedAt = Date()
      record.item.status = .ready
      try saveItem(record.item)
      try database.execute(
        "UPDATE processed SET data = ? WHERE capture_id = ?",
        [.text(try encode(processed)), .text(id.uuidString)])
      try replaceEntities(processed.entities, captureID: id)
      let currentContext = PlanContext(processed)
      for var action in record.actions {
        if let execution = record.executions.first(where: { $0.actionID == action.id }),
          !execution.retryAllowed
        {
          continue
        }
        if action.refreshSourceContext(from: previousContext, to: currentContext) {
          try saveAction(action)
          try audit("action.contextUpdated", subjectID: action.id, captureID: id)
        }
      }
      try audit("interpretation.reviewed", subjectID: id, captureID: id)
    }
  }

  public func updateCalendarAction(id: UUID, draft: CalendarDraft, expectedRevision: Int) throws {
    try draft.validate()
    try database.transaction {
      var action = try requireAction(id)
      guard action.revision == expectedRevision else { throw LayerError.staleRevision }
      guard case .calendar = action.payload else { throw LayerError.invalidCalendarDraft }
      guard ![.executing, .completed, .cancelled].contains(action.state) else {
        throw LayerError.actionLocked
      }
      let execution: ActionExecution? = try load(
        "SELECT data FROM executions WHERE action_id = ?", id)
      if let execution, !execution.retryAllowed { throw LayerError.actionLocked }
      action.payload = .calendar(draft)
      action.state = .validated
      try saveAction(action)
      action.state = .awaitingApproval
      action.revision += 1
      action.lastReviewedRevision = action.revision
      action.metadata.modifiedAt = Date()
      try saveAction(action)
      try audit("action.validated", subjectID: id, captureID: action.capturedItemID)
    }
  }

  public func claimCalendarExecution(id: UUID, approvedRevision: Int) throws -> ExecutionClaim {
    try database.transaction {
      var action = try requireAction(id)
      let existing: ActionExecution? = try load(
        "SELECT data FROM executions WHERE action_id = ?", id)
      if let receipt = existing?.receipt { return .completed(receipt) }
      guard action.revision == approvedRevision else { throw LayerError.staleRevision }
      if let existing, !existing.retryAllowed { throw LayerError.actionLocked }
      guard
        action.state == .awaitingApproval
          || (action.state == .failed && existing?.retryAllowed == true)
      else {
        throw LayerError.approvalRequired
      }
      guard case .calendar(let draft) = action.payload else {
        throw LayerError.invalidCalendarDraft
      }
      try draft.validate()
      let execution = ActionExecution(
        actionID: id, approvedRevision: approvedRevision,
        attempt: (existing?.attempt ?? 0) + 1, now: Date())
      action.state = .executing
      try saveAction(action)
      try saveExecution(execution)
      try audit("action.approved", subjectID: id, captureID: action.capturedItemID)
      return .claimed(action, execution)
    }
  }

  public func cancelAction(id: UUID) throws {
    try database.transaction {
      var action = try requireAction(id)
      guard ![.executing, .completed].contains(action.state) else { throw LayerError.actionLocked }
      action.state = .cancelled
      action.metadata.modifiedAt = Date()
      try saveAction(action)
      try audit("action.cancelled", subjectID: id, captureID: action.capturedItemID)
    }
  }

  public func completeExecution(actionID: UUID, receipt: ExecutionReceipt) throws {
    try database.transaction {
      var action = try requireAction(actionID)
      guard
        var execution: ActionExecution = try load(
          "SELECT data FROM executions WHERE action_id = ?", actionID),
        execution.status == .executing, receipt.actionID == actionID,
        !receipt.externalIdentifier.isEmpty
      else { throw LayerError.actionLocked }
      action.state = .completed
      execution.status = .completed
      execution.receipt = receipt
      execution.retryAllowed = false
      try saveAction(action)
      try saveExecution(execution)
      try audit("action.completed", subjectID: actionID, captureID: action.capturedItemID)
    }
  }

  public func failExecution(actionID: UUID, message: String, retryAllowed: Bool) throws {
    try database.transaction {
      try markFailure(actionID: actionID, message: message, retryAllowed: retryAllowed)
    }
  }

  private func markFailure(actionID: UUID, message: String, retryAllowed: Bool) throws {
    var action = try requireAction(actionID)
    guard
      var execution: ActionExecution = try load(
        "SELECT data FROM executions WHERE action_id = ?", actionID),
      execution.status == .executing
    else { throw LayerError.actionLocked }
    action.state = .failed
    execution.status = retryAllowed ? .failed : .indeterminate
    execution.failure = message
    execution.retryAllowed = retryAllowed
    try saveAction(action)
    try saveExecution(execution)
    try audit("action.failed", subjectID: actionID, captureID: action.capturedItemID)
  }

  public func deleteCapture(id: UUID) throws {
    try database.transaction {
      if let record = try record(id: id),
        record.executions.contains(where: { $0.status == .executing })
      {
        throw LayerError.actionLocked
      }
      try database.execute("DELETE FROM captures WHERE id = ?", [.text(id.uuidString)])
    }
    try database.execute("PRAGMA wal_checkpoint(TRUNCATE)")
  }

  public func workspaces() throws -> [Workspace] {
    try decodeRows("SELECT data FROM workspaces ORDER BY rowid DESC")
  }

  public func createWorkspace(_ workspace: Workspace) throws {
    try database.execute(
      "INSERT INTO workspaces VALUES (?, ?)",
      [.text(workspace.id.uuidString), .text(try encode(workspace))])
  }

  public func assign(captureID: UUID, workspaceID: UUID) throws {
    try database.transaction {
      try database.execute(
        "INSERT OR IGNORE INTO workspace_items VALUES (?, ?)",
        [.text(workspaceID.uuidString), .text(captureID.uuidString)])
      try audit("workspace.itemAdded", subjectID: workspaceID, captureID: captureID)
    }
  }

  public func captureIDs(workspaceID: UUID) throws -> [UUID] {
    try database.rows(
      "SELECT capture_id FROM workspace_items WHERE workspace_id = ?",
      [.text(workspaceID.uuidString)]
    ).compactMap { UUID(uuidString: $0[0]) }
  }

  public func deleteWorkspace(id: UUID) throws {
    try database.execute("DELETE FROM workspaces WHERE id = ?", [.text(id.uuidString)])
  }

  public func deleteAll() throws {
    try database.transaction {
      let records = try captures()
      guard !records.contains(where: { $0.executions.contains(where: { $0.status == .executing }) })
      else {
        throw LayerError.actionLocked
      }
      try database.execute("DELETE FROM captures")
      try database.execute("DELETE FROM workspaces")
      try database.execute("DELETE FROM audit")
    }
    try database.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    try database.execute("VACUUM")
  }

  public func auditEvents() throws -> [AuditEvent] {
    try decodeRows("SELECT data FROM audit ORDER BY rowid")
  }

  private func requireAction(_ id: UUID) throws -> ActionProposal {
    guard let action: ActionProposal = try load("SELECT data FROM actions WHERE id = ?", id) else {
      throw LayerError.notFound
    }
    return action
  }

  private func saveItem(_ item: CapturedItem) throws {
    var updated = item
    updated.metadata.modifiedAt = Date()
    try database.execute(
      "UPDATE captures SET data = ? WHERE id = ?",
      [.text(try encode(updated)), .text(item.id.uuidString)])
  }

  private func saveAction(_ action: ActionProposal) throws {
    var updated = action
    updated.metadata.modifiedAt = Date()
    try database.execute(
      "UPDATE actions SET data = ? WHERE id = ?",
      [.text(try encode(updated)), .text(action.id.uuidString)])
  }

  private func saveExecution(_ execution: ActionExecution) throws {
    try database.execute(
      "INSERT OR REPLACE INTO executions VALUES (?, ?)",
      [.text(execution.actionID.uuidString), .text(try encode(execution))])
  }

  private func saveJob(_ job: ProcessingJob) throws {
    try database.execute(
      "INSERT OR REPLACE INTO jobs VALUES (?, ?)",
      [.text(job.capturedItemID.uuidString), .text(try encode(job))])
  }

  private func replaceEntities(_ entities: [ExtractedEntity], captureID: UUID) throws {
    try database.execute("DELETE FROM entities WHERE capture_id = ?", [.text(captureID.uuidString)])
    for entity in entities {
      try database.execute(
        "INSERT INTO entities VALUES (?, ?, ?, ?)",
        [
          .text(entity.id.uuidString), .text(captureID.uuidString), .text(entity.kind.rawValue),
          .text(try encode(entity)),
        ])
    }
  }

  private func audit(_ kind: String, subjectID: UUID, captureID: UUID) throws {
    let event = AuditEvent(kind: kind, subjectID: subjectID)
    try database.execute(
      "INSERT INTO audit VALUES (?, ?, ?)",
      [.text(event.id.uuidString), .text(captureID.uuidString), .text(try encode(event))])
  }

  private func encode<T: Encodable>(_ value: T) throws -> String {
    String(decoding: try encoder.encode(value), as: UTF8.self)
  }

  private func load<T: Decodable>(_ sql: String, _ id: UUID) throws -> T? {
    let rows: [T] = try decodeRows(sql, [.text(id.uuidString)])
    return rows.first
  }

  private func decodeRows<T: Decodable>(_ sql: String, _ bindings: [SQLiteValue] = []) throws -> [T]
  {
    try database.rows(sql, bindings).map { try decoder.decode(T.self, from: Data($0[0].utf8)) }
  }
}
