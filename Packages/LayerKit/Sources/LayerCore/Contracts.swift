import Foundation

public enum LayerError: String, Error, LocalizedError, Sendable {
  case emptyContent, contentTooLarge, unsafeURL, invalidInterpretation, invalidCalendarDraft
  case notFound, invalidWorkspace, actionLocked, staleRevision, approvalRequired, storageUnavailable

  public var errorDescription: String? {
    switch self {
    case .emptyContent: "Add some text or a web link."
    case .contentTooLarge: "This capture exceeds the 64 KB text limit. Share a shorter selection."
    case .unsafeURL: "Use a public HTTP or HTTPS link without embedded credentials."
    case .invalidInterpretation:
      "The interpretation could not be validated. Your original capture is saved."
    case .invalidCalendarDraft:
      "Review the title, time zone and dates. The end must follow the start, within seven days."
    case .notFound: "This item is no longer available."
    case .invalidWorkspace: "Enter a space name of 1–100 characters."
    case .actionLocked: "This action is already running, completed, or awaiting reconciliation."
    case .staleRevision: "This action changed. Review the current details before approving."
    case .approvalRequired: "Review and save the event details before approving this action."
    case .storageUnavailable:
      "Shared storage is unavailable. Check the App Group and signing configuration."
    }
  }
}

public enum SafeWebURL {
  public static func validate(_ text: String) throws -> URL {
    guard let components = URLComponents(string: text),
      let scheme = components.scheme?.lowercased(), ["https", "http"].contains(scheme),
      let host = components.host?.lowercased(), !host.isEmpty,
      components.user == nil, components.password == nil,
      let url = components.url
    else { throw LayerError.unsafeURL }
    let stripped = host.trimmingCharacters(in: CharacterSet(charactersIn: "[]."))
    guard stripped.contains("."), !stripped.hasSuffix(".local"),
      !stripped.hasSuffix(".localhost"), !stripped.contains(":"),
      stripped != "localhost", stripped != "0.0.0.0"
    else { throw LayerError.unsafeURL }
    let labels = stripped.split(separator: ".", omittingEmptySubsequences: false)
    let numericAddress = labels.allSatisfy { Int($0) != nil || $0.hasPrefix("0x") }
    if numericAddress {
      let parts = labels.compactMap { Int($0) }
      guard labels.count == 4, parts.count == 4,
        zip(labels, parts).allSatisfy({ String($0.0) == String($0.1) }),
        parts.allSatisfy({ (0...255).contains($0) }), parts[0] < 224,
        ![0, 10, 127].contains(parts[0]),
        !(parts[0] == 100 && (64...127).contains(parts[1])),
        !(parts[0] == 169 && parts[1] == 254),
        !(parts[0] == 192 && parts[1] == 168),
        !(parts[0] == 198 && (18...19).contains(parts[1])),
        !(parts[0] == 172 && (16...31).contains(parts[1]))
      else { throw LayerError.unsafeURL }
    }
    return url
  }
}

public struct Interpretation: Sendable {
  public let content: ProcessedContent
  public let actions: [ActionProposal]

  public init(content: ProcessedContent, actions: [ActionProposal]) throws {
    guard actions.count <= 8, content.entities.count <= 40, content.reviewedAt == nil,
      content.intent.confirmation != .userConfirmed,
      content.intent.provenance.capturedItemID == content.capturedItemID,
      content.entities.allSatisfy({
        $0.confidence.isFinite && (0...1).contains($0.confidence)
          && $0.provenance.capturedItemID == content.capturedItemID
          && $0.confirmation != .userConfirmed
      }), Set(content.entities.map(\.id)).count == content.entities.count,
      actions.allSatisfy({
        $0.capturedItemID == content.capturedItemID && $0.state == .proposed && $0.revision == 0
          && $0.lastReviewedRevision == nil
      })
    else {
      throw LayerError.invalidInterpretation
    }
    for action in actions {
      if case .openURL(let url) = action.payload { _ = try SafeWebURL.validate(url.absoluteString) }
      if case .calendar(let draft) = action.payload, draft.dateConfirmed {
        throw LayerError.invalidInterpretation
      }
    }
    self.content = content
    self.actions = actions
  }
}

public protocol IntelligenceService: Sendable {
  var version: String { get }
  func interpret(_ item: CapturedItem, now: Date) async throws -> Interpretation
}

public enum ExecutionClaim: Sendable {
  case claimed(ActionProposal, ActionExecution)
  case completed(ExecutionReceipt)
}

public protocol LayerRepository: Sendable {
  func capture(_ item: CapturedItem) async throws
  func captures() async throws -> [CaptureRecord]
  func record(id: UUID) async throws -> CaptureRecord?
  func beginProcessing(id: UUID) async throws -> Bool
  func completeProcessing(id: UUID, interpretation: Interpretation) async throws
  func failProcessing(id: UUID) async throws
  func recoverInterruptedWork() async throws
  func review(id: UUID, summary: String, entities: [ExtractedEntity], confirmIntent: Bool)
    async throws
  func updateCalendarAction(id: UUID, draft: CalendarDraft, expectedRevision: Int) async throws
  func cancelAction(id: UUID) async throws
  func claimCalendarExecution(id: UUID, approvedRevision: Int) async throws -> ExecutionClaim
  func completeExecution(actionID: UUID, receipt: ExecutionReceipt) async throws
  func failExecution(actionID: UUID, message: String, retryAllowed: Bool) async throws
  func deleteCapture(id: UUID) async throws
  func workspaces() async throws -> [Workspace]
  func createWorkspace(_ workspace: Workspace) async throws
  func assign(captureID: UUID, workspaceID: UUID) async throws
  func captureIDs(workspaceID: UUID) async throws -> [UUID]
  func deleteWorkspace(id: UUID) async throws
  func deleteAll() async throws
  func auditEvents() async throws -> [AuditEvent]
}

public struct CapturePipeline: Sendable {
  private let repository: any LayerRepository
  private let intelligence: any IntelligenceService

  public init(repository: any LayerRepository, intelligence: any IntelligenceService) {
    self.repository = repository
    self.intelligence = intelligence
  }

  public func process(id: UUID, now: Date = Date()) async throws {
    guard try await repository.beginProcessing(id: id) else { return }
    do {
      try Task.checkCancellation()
      guard let record = try await repository.record(id: id) else { throw LayerError.notFound }
      let interpretation = try await intelligence.interpret(record.item, now: now)
      try Task.checkCancellation()
      try await repository.completeProcessing(id: id, interpretation: interpretation)
    } catch {
      try await repository.failProcessing(id: id)
      throw error
    }
  }
}
