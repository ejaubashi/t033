#if os(iOS)
  import Foundation
  @preconcurrency import EventKit
  import LayerCore
  import LayerActions

  @MainActor
  public final class EventKitCalendarAdapter: CalendarEventExecutor {
    private let store = EKEventStore()

    public init() {}

    public func permissionState() async -> PermissionState {
      switch EKEventStore.authorizationStatus(for: .event) {
      case .fullAccess, .writeOnly: .granted
      case .notDetermined: .notDetermined
      case .denied: .denied
      case .restricted: .restricted
      @unknown default: .restricted
      }
    }

    public func requestAuthorization() async throws -> PermissionState {
      do {
        _ = try await store.requestWriteOnlyAccessToEvents()
        return await permissionState()
      } catch {
        throw CalendarFailure.permissionDenied
      }
    }

    public func createEvent(_ draft: CalendarDraft, actionID: UUID) async throws -> ExecutionReceipt
    {
      try draft.validate()
      guard await permissionState() == .granted else { throw CalendarFailure.permissionDenied }
      guard let calendar = store.defaultCalendarForNewEvents, calendar.allowsContentModifications
      else {
        throw CalendarFailure.noCalendar
      }
      let event = EKEvent(eventStore: store)
      event.calendar = calendar
      event.title = draft.title
      event.location = draft.location
      event.startDate = draft.start
      event.endDate = draft.end
      event.timeZone = TimeZone(identifier: draft.timeZoneIdentifier)
      event.notes = draft.notes.isEmpty ? nil : draft.notes
      do {
        try store.save(event, span: .thisEvent, commit: true)
      } catch {
        throw CalendarFailure.saveUncertain
      }
      guard let identifier = event.eventIdentifier, !identifier.isEmpty else {
        throw CalendarFailure.saveUncertain
      }
      return ExecutionReceipt(actionID: actionID, externalIdentifier: identifier)
    }
  }
#endif
