import Foundation

public struct RecordMetadata: Codable, Equatable, Sendable {
  public let id: UUID
  public let schemaVersion: Int
  public let createdAt: Date
  public var modifiedAt: Date

  public init(id: UUID = UUID(), now: Date = Date()) {
    self.id = id
    schemaVersion = 1
    createdAt = now
    modifiedAt = now
  }
}

public enum ContentKind: String, Codable, CaseIterable, Sendable {
  case text, url
}

public struct ContentSource: Codable, Equatable, Sendable {
  public enum Origin: String, Codable, Sendable {
    case manual, clipboard, shareExtension, fixture, unknown
  }

  public let origin: Origin
  public let applicationName: String?
  public let originalURL: URL?

  public init(origin: Origin, applicationName: String? = nil, originalURL: URL? = nil) {
    self.origin = origin
    self.applicationName = applicationName
    self.originalURL = originalURL
  }

  public var label: String {
    switch origin {
    case .manual: "Manual capture"
    case .clipboard: "Explicit paste"
    case .shareExtension: "Share Extension · source app unknown"
    case .fixture: "Example fixture"
    case .unknown: "Unknown source"
    }
  }
}

public enum ProcessingStatus: String, Codable, Sendable {
  case captured, processing, needsReview, ready, failed
}

public struct CapturedItem: Codable, Equatable, Identifiable, Sendable {
  public var metadata: RecordMetadata
  public var id: UUID { metadata.id }
  public let kind: ContentKind
  public let originalContent: String
  public let source: ContentSource
  public var status: ProcessingStatus

  public init(content: String, kind: ContentKind, source: ContentSource, now: Date = Date()) throws
  {
    let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { throw LayerError.emptyContent }
    guard content.utf8.count <= 65_536 else { throw LayerError.contentTooLarge }
    if kind == .url { _ = try SafeWebURL.validate(trimmed) }
    metadata = RecordMetadata(now: now)
    self.kind = kind
    originalContent = content
    self.source = source
    status = .captured
  }
}

public enum ConfirmationStatus: String, Codable, Sendable {
  case inferred, explicit, userConfirmed
}

public struct Provenance: Codable, Equatable, Sendable {
  public let capturedItemID: UUID
  public let excerpt: String
  public let method: String

  public init(capturedItemID: UUID, excerpt: String, method: String) {
    self.capturedItemID = capturedItemID
    self.excerpt = excerpt
    self.method = method
  }
}

public struct ExtractedEntity: Codable, Equatable, Identifiable, Sendable {
  public enum Kind: String, Codable, Sendable {
    case person, place, dateExpression, groupSize, organization, product, document
  }

  public var metadata: RecordMetadata
  public var id: UUID { metadata.id }
  public let kind: Kind
  public var value: String
  public let confidence: Double
  public var confirmation: ConfirmationStatus
  public let provenance: Provenance

  public init(kind: Kind, value: String, confidence: Double, provenance: Provenance, now: Date)
    throws
  {
    guard confidence.isFinite, (0...1).contains(confidence), !value.isEmpty else {
      throw LayerError.invalidInterpretation
    }
    metadata = RecordMetadata(now: now)
    self.kind = kind
    self.value = value
    self.confidence = confidence
    confirmation = .explicit
    self.provenance = provenance
  }
}

public struct EntityRelationship: Codable, Equatable, Identifiable, Sendable {
  public let metadata: RecordMetadata
  public var id: UUID { metadata.id }
  public let fromEntityID: UUID
  public let toEntityID: UUID
  public let relation: String
  public let provenance: Provenance
  public let confidence: Double
}

public struct UserIntent: Codable, Equatable, Identifiable, Sendable {
  public enum Kind: String, Codable, Sendable { case organizeMeal, visitPlace, reviewContent }
  public var metadata: RecordMetadata
  public var id: UUID { metadata.id }
  public let kind: Kind
  public var confirmation: ConfirmationStatus
  public let provenance: Provenance

  public init(kind: Kind, provenance: Provenance, now: Date) {
    metadata = RecordMetadata(now: now)
    self.kind = kind
    confirmation = .inferred
    self.provenance = provenance
  }
}

public struct ProcessedContent: Codable, Equatable, Identifiable, Sendable {
  public var metadata: RecordMetadata
  public var id: UUID { metadata.id }
  public let capturedItemID: UUID
  public let processorVersion: String
  public var summary: String
  public var entities: [ExtractedEntity]
  public var intent: UserIntent
  public var clarification: [String]
  public var reviewedAt: Date?

  public init(
    item: CapturedItem, processorVersion: String, summary: String,
    entities: [ExtractedEntity], intent: UserIntent, clarification: [String], now: Date
  ) {
    metadata = RecordMetadata(now: now)
    capturedItemID = item.id
    self.processorVersion = processorVersion
    self.summary = summary
    self.entities = entities
    self.intent = intent
    self.clarification = clarification
  }

  public func value(for kind: ExtractedEntity.Kind) -> String? {
    entities.first { $0.kind == kind }?.value
  }
}

public struct CalendarDraft: Codable, Equatable, Sendable {
  public var title: String
  public var location: String
  public var start: Date?
  public var end: Date?
  public var timeZoneIdentifier: String
  public var notes: String
  public var dateConfirmed: Bool

  public init(
    title: String, location: String = "", start: Date? = nil, end: Date? = nil,
    timeZoneIdentifier: String = TimeZone.current.identifier,
    notes: String = "", dateConfirmed: Bool = false
  ) {
    self.title = title
    self.location = location
    self.start = start
    self.end = end
    self.timeZoneIdentifier = timeZoneIdentifier
    self.notes = notes
    self.dateConfirmed = dateConfirmed
  }

  public func validate() throws {
    guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      title.count <= 300, location.count <= 500, notes.utf8.count <= 8_192,
      dateConfirmed, let start, let end, end > start,
      end.timeIntervalSince(start) <= 7 * 24 * 3_600,
      TimeZone(identifier: timeZoneIdentifier) != nil
    else {
      throw LayerError.invalidCalendarDraft
    }
  }
}

public enum ActionPayload: Codable, Equatable, Sendable {
  case calendar(CalendarDraft)
  case openURL(URL)
  case draftMessage(String)
}

public enum ActionState: String, Codable, Sendable {
  case proposed, validated, awaitingApproval, executing, completed, failed, cancelled
}

public struct ActionProposal: Codable, Equatable, Identifiable, Sendable {
  public var metadata: RecordMetadata
  public var id: UUID { metadata.id }
  public let capturedItemID: UUID
  public let title: String
  public var payload: ActionPayload
  public var state: ActionState
  public var revision: Int
  public var lastReviewedRevision: Int?

  public init(capturedItemID: UUID, title: String, payload: ActionPayload, now: Date = Date()) {
    metadata = RecordMetadata(now: now)
    self.capturedItemID = capturedItemID
    self.title = title
    self.payload = payload
    state = .proposed
    revision = 0
    lastReviewedRevision = nil
  }
}

public struct ExecutionReceipt: Codable, Equatable, Identifiable, Sendable {
  public let id: UUID
  public let actionID: UUID
  public let externalIdentifier: String
  public let completedAt: Date
  public let integration: String

  public init(actionID: UUID, externalIdentifier: String, completedAt: Date = Date()) {
    id = UUID()
    self.actionID = actionID
    self.externalIdentifier = externalIdentifier
    self.completedAt = completedAt
    integration = "eventkit.calendar"
  }
}

public struct ActionExecution: Codable, Equatable, Identifiable, Sendable {
  public enum Status: String, Codable, Sendable { case executing, completed, failed, indeterminate }
  public let id: UUID
  public let actionID: UUID
  public let approvedRevision: Int
  public var attempt: Int
  public var status: Status
  public let approvedAt: Date
  public var receipt: ExecutionReceipt?
  public var failure: String?
  public var retryAllowed: Bool

  public init(actionID: UUID, approvedRevision: Int, attempt: Int, now: Date) {
    id = UUID()
    self.actionID = actionID
    self.approvedRevision = approvedRevision
    self.attempt = attempt
    status = .executing
    approvedAt = now
    retryAllowed = false
  }
}

public struct Workspace: Codable, Equatable, Identifiable, Sendable {
  public let metadata: RecordMetadata
  public var id: UUID { metadata.id }
  public let name: String

  public init(name: String, now: Date = Date()) throws {
    let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, name.count <= 100 else { throw LayerError.invalidWorkspace }
    metadata = RecordMetadata(now: now)
    self.name = name
  }
}

public enum PermissionState: String, Codable, Sendable {
  case notDetermined, granted, denied, restricted
}

public struct Integration: Codable, Equatable, Identifiable, Sendable {
  public let id: String
  public let name: String
  public let capabilities: [String]
  public let authorization: PermissionState
}

public struct PermissionGrant: Codable, Equatable, Sendable {
  public let integrationID: String
  public let state: PermissionState
  public let observedAt: Date
}

public struct ProcessingJob: Codable, Equatable, Identifiable, Sendable {
  public enum Status: String, Codable, Sendable { case queued, processing, completed, failed }
  public let id: UUID
  public let capturedItemID: UUID
  public var status: Status
  public var attempts: Int
  public var modifiedAt: Date

  public init(capturedItemID: UUID, now: Date) {
    id = UUID()
    self.capturedItemID = capturedItemID
    status = .queued
    attempts = 0
    modifiedAt = now
  }
}

public struct AuditEvent: Codable, Equatable, Identifiable, Sendable {
  public let id: UUID
  public let kind: String
  public let subjectID: UUID
  public let timestamp: Date

  public init(kind: String, subjectID: UUID, now: Date = Date()) {
    id = UUID()
    self.kind = kind
    self.subjectID = subjectID
    timestamp = now
  }
}

public struct CaptureRecord: Codable, Equatable, Identifiable, Sendable {
  public var id: UUID { item.id }
  public var item: CapturedItem
  public var processed: ProcessedContent?
  public var actions: [ActionProposal]
  public var executions: [ActionExecution]
  public var job: ProcessingJob

  public init(item: CapturedItem) {
    self.item = item
    actions = []
    executions = []
    job = ProcessingJob(capturedItemID: item.id, now: item.metadata.createdAt)
  }
}
