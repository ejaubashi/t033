import Foundation
import LayerActions
import LayerCore
import LayerIntegrations
import LayerIntelligence
import LayerPersistence
import Observation

@MainActor
@Observable
final class AppModel {
  private let repository: any LayerRepository
  private let pipeline: CapturePipeline
  let calendar: EventKitCalendarAdapter
  private let coordinator: CalendarActionCoordinator
  private var started = false

  var records: [CaptureRecord] = []
  var spaces: [Workspace] = []
  var memberships: [UUID: Set<UUID>] = [:]
  var calendarPermission: PermissionState = .notDetermined
  var errorMessage: String?
  var isLoading = true

  init(repository: any LayerRepository, calendar: EventKitCalendarAdapter) {
    self.repository = repository
    self.calendar = calendar
    pipeline = CapturePipeline(repository: repository, intelligence: DeterministicIntelligence())
    coordinator = CalendarActionCoordinator(repository: repository, executor: calendar)
  }

  func start() async {
    guard !started else { return }
    started = true
    isLoading = true
    do {
      try await repository.recoverInterruptedWork()
      try await applyRetention()
      try await load()
      await processPending()
    } catch {
      started = false
      report(error)
    }
    isLoading = false
  }

  func refresh() async {
    if !started {
      await start()
      return
    }
    guard !isLoading else { return }
    do {
      try await applyRetention()
      try await load()
      await processPending()
    } catch { report(error) }
  }

  func capture(content: String, kind: ContentKind, origin: ContentSource.Origin) async -> Bool {
    do {
      let url =
        kind == .url
        ? try SafeWebURL.validate(content.trimmingCharacters(in: .whitespacesAndNewlines)) : nil
      let item = try CapturedItem(
        content: content, kind: kind, source: ContentSource(origin: origin, originalURL: url))
      try await repository.capture(item)
      do {
        try await load()
        try await pipeline.process(id: item.id)
        try await load()
      } catch { report(error) }
      return true
    } catch {
      report(error)
      return false
    }
  }

  func retryProcessing(id: UUID) async {
    do {
      try await pipeline.process(id: id)
      try await load()
    } catch { report(error) }
  }

  func saveReview(id: UUID, summary: String, entities: [ExtractedEntity], confirmIntent: Bool) async
    -> Bool
  {
    do {
      try await repository.review(
        id: id, summary: summary, entities: entities, confirmIntent: confirmIntent)
      try await load()
      return true
    } catch {
      report(error)
      return false
    }
  }

  func saveCalendar(action: ActionProposal, draft: CalendarDraft) async throws -> ActionProposal {
    try await repository.updateCalendarAction(
      id: action.id, draft: draft, expectedRevision: action.revision)
    try await load()
    guard let updated = records.flatMap(\.actions).first(where: { $0.id == action.id }) else {
      throw LayerError.notFound
    }
    return updated
  }

  func executeCalendar(action: ActionProposal) async throws -> ExecutionReceipt {
    do {
      let receipt = try await coordinator.approveAndExecute(
        actionID: action.id, revision: action.revision)
      try await load()
      return receipt
    } catch {
      try? await load()
      throw error
    }
  }

  func cancelAction(id: UUID) async throws {
    try await repository.cancelAction(id: id)
    try await load()
  }

  func authorizeCalendar() async {
    do { calendarPermission = try await calendar.requestAuthorization() } catch { report(error) }
  }

  func delete(id: UUID) async -> Bool {
    do {
      try await repository.deleteCapture(id: id)
      try await load()
      return true
    } catch {
      report(error)
      return false
    }
  }

  func createSpace(name: String) async -> Workspace? {
    do {
      let space = try Workspace(name: name)
      try await repository.createWorkspace(space)
      try await load()
      return space
    } catch {
      report(error)
      return nil
    }
  }

  func assign(captureID: UUID, workspaceID: UUID) async -> Bool {
    do {
      try await repository.assign(captureID: captureID, workspaceID: workspaceID)
      try await load()
      return true
    } catch {
      report(error)
      return false
    }
  }

  func deleteSpace(id: UUID) async {
    do {
      try await repository.deleteWorkspace(id: id)
      try await load()
    } catch { report(error) }
  }

  func deleteAll() async {
    do {
      try await repository.deleteAll()
      try await load()
    } catch { report(error) }
  }

  func auditEvents() async -> [AuditEvent] {
    do { return try await repository.auditEvents() } catch {
      report(error)
      return []
    }
  }

  func message(for error: Error) -> String {
    if let error = error as? LayerError { return error.errorDescription ?? "The operation failed." }
    if let error = error as? CalendarFailure {
      return error.errorDescription ?? "Calendar is unavailable."
    }
    return
      "The operation could not be completed. Try reopening LAYER and checking the current state."
  }

  private func report(_ error: Error) { errorMessage = message(for: error) }

  private func load() async throws {
    records = try await repository.captures()
    spaces = try await repository.workspaces()
    for space in spaces {
      memberships[space.id] = Set(try await repository.captureIDs(workspaceID: space.id))
    }
    memberships = memberships.filter { key, _ in spaces.contains(where: { $0.id == key }) }
    calendarPermission = await calendar.permissionState()
  }

  private func processPending() async {
    for record in records where record.item.status == .captured {
      do { try await pipeline.process(id: record.id) } catch { report(error) }
    }
    do { try await load() } catch { report(error) }
  }

  private func applyRetention() async throws {
    let days = UserDefaults.standard.integer(forKey: "retentionDays")
    guard [30, 90].contains(days) else { return }
    let cutoff = Date().addingTimeInterval(-Double(days) * 86_400)
    for record in try await repository.captures() where record.item.metadata.createdAt < cutoff {
      do { try await repository.deleteCapture(id: record.id) } catch LayerError.actionLocked {
        continue
      }
    }
  }
}
