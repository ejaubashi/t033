import Foundation
import LayerCore
import LayerIntelligence
import Testing

@testable import LayerPersistence

private func revise(
  _ repository: SQLiteLayerRepository, item: CapturedItem, title: String? = nil,
  values: [ExtractedEntity.Kind: String] = [:]
) async throws -> CaptureRecord {
  let before = try #require(await repository.record(id: item.id))
  let processed = try #require(before.processed)
  let entities = processed.entities.map { entity in
    var updated = entity
    if let value = values[entity.kind] { updated.value = value }
    return updated
  }
  try await repository.review(
    id: item.id, summary: title ?? processed.summary,
    entities: entities, confirmIntent: true)
  return try #require(await repository.record(id: item.id))
}

@Test func planContextSeedsFactsAndKeepsDatesUnresolved() async throws {
  let interpretation = try await DeterministicIntelligence().interpret(
    capture(), now: referenceDate)
  let context = PlanContext(interpretation.content)
  let action = try #require(interpretation.actions.first)
  guard case .calendar(let draft) = action.payload else {
    Issue.record("Expected calendar proposal")
    return
  }
  #expect(draft.title == context.title)
  #expect(draft.location == "Milan")
  #expect(draft.notes == "For 4 people.")
  #expect(context.dateExpression == "Saturday evening")
  #expect(draft.start == nil && draft.end == nil && !draft.dateConfirmed)
}

@Test func unreviewedCalendarProposalFollowsCorrectedCapture() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let item = try capture()
  try await store.repository.capture(item)
  try await CapturePipeline(repository: store.repository, intelligence: DeterministicIntelligence())
    .process(id: item.id)
  let updated = try await revise(
    store.repository, item: item, title: "Dinner in Bologna",
    values: [.place: "Bologna", .groupSize: "6"])
  let action = try #require(updated.calendarActions.first)
  guard case .calendar(let draft) = action.payload else {
    Issue.record("Expected calendar proposal")
    return
  }
  #expect(draft.title == "Dinner in Bologna")
  #expect(draft.location == "Bologna")
  #expect(draft.notes == "For 6 people.")
  #expect(action.revision == 1 && action.state == .proposed)
  #expect(updated.item.originalContent == item.originalContent)
  #expect(
    updated.actions.contains { proposal in
      if case .openURL(let url) = proposal.payload {
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
          .contains { $0.name == "query" && $0.value == "restaurants in Bologna" } == true
      }
      return false
    })
  #expect(
    updated.actions.contains { proposal in
      if case .draftMessage(let reply) = proposal.payload { return reply.contains("in Bologna") }
      return false
    })
  let reopened = try SQLiteLayerRepository(url: store.url)
  #expect(try await reopened.record(id: item.id)?.calendarActions.first == action)
  #expect(try await reopened.auditEvents().contains { $0.kind == "action.contextUpdated" })
}

@Test func captureCorrectionPreservesEditedEventAndInvalidatesApproval() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let (item, originalAction) = try await preparedAction(in: store.repository)
  let updated = try await revise(
    store.repository, item: item, title: "A different plan",
    values: [.place: "Bologna", .groupSize: "6"])
  let action = try #require(updated.calendarActions.first)
  guard case .calendar(let draft) = action.payload else {
    Issue.record("Expected calendar proposal")
    return
  }
  #expect(draft.title == reviewedDraft().title)
  #expect(draft.location == reviewedDraft().location)
  #expect(draft.notes == reviewedDraft().notes)
  #expect(draft.start == reviewedDraft().start && draft.end == reviewedDraft().end)
  #expect(!draft.dateConfirmed)
  #expect(action.revision == originalAction.revision + 1 && action.state == .proposed)
  await #expect(throws: LayerError.staleRevision) {
    try await store.repository.claimCalendarExecution(
      id: action.id, approvedRevision: originalAction.revision)
  }
  await #expect(throws: LayerError.approvalRequired) {
    try await store.repository.claimCalendarExecution(
      id: action.id, approvedRevision: action.revision)
  }
}

@Test func changedDateExpressionRequiresNewExactDates() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let (item, _) = try await preparedAction(in: store.repository)
  let updated = try await revise(
    store.repository, item: item, values: [.dateExpression: "Sunday evening"])
  let action = try #require(updated.calendarActions.first)
  guard case .calendar(let draft) = action.payload else {
    Issue.record("Expected calendar proposal")
    return
  }
  #expect(draft.start == nil && draft.end == nil && !draft.dateConfirmed)
  #expect(draft.timeZoneIdentifier == "Europe/Rome")
}

@Test func confirmingUnchangedFactsKeepsReviewedActionValid() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let (item, action) = try await preparedAction(in: store.repository)
  let updated = try await revise(store.repository, item: item)
  #expect(updated.calendarActions.first == action)
  #expect(updated.processed?.intent.confirmation == .userConfirmed)
}

@Test func completedReceiptAndEventSurviveCaptureCorrection() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let (item, action) = try await preparedAction(in: store.repository)
  _ = try await store.repository.claimCalendarExecution(
    id: action.id, approvedRevision: action.revision)
  let receipt = ExecutionReceipt(
    actionID: action.id, externalIdentifier: "existing-event", completedAt: referenceDate)
  try await store.repository.completeExecution(actionID: action.id, receipt: receipt)
  let before = try #require(await store.repository.record(id: item.id))
  let updated = try await revise(store.repository, item: item, values: [.place: "Bologna"])
  #expect(updated.calendarActions == before.calendarActions)
  #expect(updated.executions.first?.receipt == receipt)
  #expect(updated.processed?.value(for: .place) == "Bologna")
}

@Test func editingSourceCannotUnlockIndeterminateExecution() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let (item, action) = try await preparedAction(in: store.repository)
  _ = try await store.repository.claimCalendarExecution(
    id: action.id, approvedRevision: action.revision)
  try await store.repository.recoverInterruptedWork()
  let before = try #require(await store.repository.record(id: item.id))
  let updated = try await revise(store.repository, item: item, values: [.place: "Bologna"])
  #expect(updated.calendarActions == before.calendarActions)
  #expect(updated.executions.first?.status == .indeterminate)
  await #expect(throws: LayerError.actionLocked) {
    try await store.repository.claimCalendarExecution(
      id: action.id, approvedRevision: action.revision)
  }
}

@Test func sourceCorrectionDuringExecutionKeepsApprovedSnapshot() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let (item, action) = try await preparedAction(in: store.repository)
  _ = try await store.repository.claimCalendarExecution(
    id: action.id, approvedRevision: action.revision)
  let updated = try await revise(store.repository, item: item, values: [.place: "Bologna"])
  #expect(updated.calendarActions.first?.payload == action.payload)
  #expect(updated.calendarActions.first?.revision == action.revision)
  #expect(updated.calendarActions.first?.state == .executing)
}

@Test func sourceAndProposalUpdatesRollBackTogether() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let (item, _) = try await preparedAction(in: store.repository)
  let before = try #require(await store.repository.record(id: item.id))
  let connection = try SQLiteConnection(url: store.url)
  try connection.execute(
    "CREATE TRIGGER reject_action_update BEFORE UPDATE ON actions BEGIN SELECT RAISE(FAIL, 'test failure'); END"
  )
  await #expect(throws: (any Error).self) {
    try await revise(store.repository, item: item, values: [.place: "Bologna"])
  }
  #expect(try await store.repository.record(id: item.id) == before)
}

@Test func pendingCalendarActionsExcludeFinishedAndCancelledWork() throws {
  let item = try capture()
  var record = CaptureRecord(item: item)
  for state: ActionState in [.proposed, .completed, .cancelled, .failed] {
    var action = ActionProposal(
      capturedItemID: item.id, title: "Event", payload: .calendar(reviewedDraft()))
    action.state = state
    record.actions.append(action)
  }
  record.actions.append(
    ActionProposal(capturedItemID: item.id, title: "Reply", payload: .draftMessage("Hello")))
  #expect(record.calendarActions.count == 4)
  #expect(record.pendingCalendarActions.map(\.state) == [.proposed, .failed])
}

@Test func sourceRefreshPreservesCustomLinksAndMessages() throws {
  let item = try capture()
  let previous = PlanContext(title: "Dinner", place: "Milan")
  let current = PlanContext(title: "Dinner", place: "Bologna")
  var link = ActionProposal(
    capturedItemID: item.id, title: "Original link",
    payload: .openURL(try SafeWebURL.validate("https://example.com")))
  var message = ActionProposal(
    capturedItemID: item.id, title: "Reply",
    payload: .draftMessage("My own reply"))
  let linkChanged = link.refreshSourceContext(from: previous, to: current)
  let messageChanged = message.refreshSourceContext(from: previous, to: current)
  #expect(!linkChanged)
  #expect(!messageChanged)
  #expect(message.payload == .draftMessage("My own reply"))
}

@Test func repeatedCorrectionsRefreshEveryUnreviewedProposal() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let item = try capture()
  try await store.repository.capture(item)
  try await CapturePipeline(repository: store.repository, intelligence: DeterministicIntelligence())
    .process(id: item.id)
  _ = try await revise(store.repository, item: item, values: [.place: "Bologna"])
  let updated = try await revise(store.repository, item: item, values: [.place: "Roma"])
  let action = try #require(updated.calendarActions.first)
  guard case .calendar(let draft) = action.payload else {
    Issue.record("Expected calendar proposal")
    return
  }
  #expect(action.revision == 2 && action.lastReviewedRevision == nil)
  #expect(draft.location == "Roma")
}

@Test func legacyReviewedActionsPreserveOwnershipAcrossCorrections() throws {
  let item = try capture()
  var original = ActionProposal(
    capturedItemID: item.id, title: "Event", payload: .calendar(reviewedDraft()))
  original.state = .awaitingApproval
  original.revision = 1
  var json = try #require(
    JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as? [String: Any])
  json.removeValue(forKey: "lastReviewedRevision")
  var restored = try JSONDecoder().decode(
    ActionProposal.self, from: JSONSerialization.data(withJSONObject: json))
  let previous = PlanContext(title: "Meal", place: "Milan")
  let next = PlanContext(title: "Meal", place: "Bologna")
  let firstRefresh = restored.refreshSourceContext(from: previous, to: next)
  #expect(firstRefresh)
  #expect(restored.lastReviewedRevision == 1)
  let secondRefresh = restored.refreshSourceContext(
    from: next, to: PlanContext(title: "Meal", place: "Roma"))
  #expect(secondRefresh)
  guard case .calendar(let draft) = restored.payload else {
    Issue.record("Expected calendar proposal")
    return
  }
  #expect(draft.title == reviewedDraft().title && draft.location == "Milan")
}

@Test func oneCaptureCanBelongToMultipleSpaces() async throws {
  let store = try TestStore()
  defer { store.cleanup() }
  let item = try capture()
  try await store.repository.capture(item)
  let first = try Workspace(name: "Travel")
  let second = try Workspace(name: "Milan weekend")
  try await store.repository.createWorkspace(first)
  try await store.repository.createWorkspace(second)
  try await store.repository.assign(captureID: item.id, workspaceID: first.id)
  try await store.repository.assign(captureID: item.id, workspaceID: second.id)
  #expect(try await store.repository.captureIDs(workspaceID: first.id) == [item.id])
  #expect(try await store.repository.captureIDs(workspaceID: second.id) == [item.id])
  try await store.repository.deleteWorkspace(id: first.id)
  #expect(try await store.repository.record(id: item.id)?.item == item)
  #expect(try await store.repository.captureIDs(workspaceID: second.id) == [item.id])
}
