import Foundation
import LayerCore

public enum CalendarFailure: String, Error, LocalizedError, Sendable {
  case permissionDenied, permissionRestricted, noCalendar, saveUncertain, unavailable

  public var errorDescription: String? {
    switch self {
    case .permissionDenied:
      "Calendar access was denied. You can enable it in Settings and approve again."
    case .permissionRestricted: "Calendar access is restricted on this device."
    case .noCalendar: "No writable calendar is available. Set up a calendar and approve again."
    case .saveUncertain:
      "Calendar could not confirm the result. Check Calendar. This action is locked to prevent duplication."
    case .unavailable: "Calendar integration is unavailable on this device."
    }
  }

  public var retryAllowed: Bool { self != .saveUncertain }
}

public protocol CalendarEventExecutor: Sendable {
  func permissionState() async -> PermissionState
  func requestAuthorization() async throws -> PermissionState
  func createEvent(_ draft: CalendarDraft, actionID: UUID) async throws -> ExecutionReceipt
}

public struct CalendarActionCoordinator: Sendable {
  private let repository: any LayerRepository
  private let executor: any CalendarEventExecutor

  public init(repository: any LayerRepository, executor: any CalendarEventExecutor) {
    self.repository = repository
    self.executor = executor
  }

  /// Call only from the user's explicit approval control, with the reviewed revision.
  public func approveAndExecute(actionID: UUID, revision: Int) async throws -> ExecutionReceipt {
    let claim = try await repository.claimCalendarExecution(
      id: actionID, approvedRevision: revision)
    switch claim {
    case .completed(let receipt):
      return receipt
    case .claimed(let action, _):
      do {
        try Task.checkCancellation()
        var permission = await executor.permissionState()
        if permission == .notDetermined { permission = try await executor.requestAuthorization() }
        guard permission == .granted else {
          throw permission == .restricted
            ? CalendarFailure.permissionRestricted : CalendarFailure.permissionDenied
        }
        guard case .calendar(let draft) = action.payload else {
          throw LayerError.invalidCalendarDraft
        }
        try draft.validate()
        try Task.checkCancellation()
        let receipt = try await executor.createEvent(draft, actionID: actionID)
        // No cancellation check after the external write. Always try to persist its receipt.
        try await repository.completeExecution(actionID: actionID, receipt: receipt)
        return receipt
      } catch {
        let knownFailure = error as? CalendarFailure
        let safeToRetry = knownFailure?.retryAllowed ?? (error is CancellationError)
        let message =
          knownFailure?.errorDescription
          ?? "Execution could not be confirmed. Check Calendar before taking further action."
        try await repository.failExecution(
          actionID: actionID, message: message, retryAllowed: safeToRetry)
        throw error
      }
    }
  }
}
