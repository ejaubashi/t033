import Foundation

/// A projection of captured facts. Relative date expressions remain unresolved.
public struct PlanContext: Equatable, Sendable {
  public let title: String
  public let place: String
  public let groupSize: String?
  public let dateExpression: String?

  public init(title: String, place: String, groupSize: String? = nil, dateExpression: String? = nil)
  {
    self.title = String(title.prefix(300))
    self.place = place
    self.groupSize = groupSize
    self.dateExpression = dateExpression
  }

  public init(_ content: ProcessedContent) {
    self.init(
      title: content.summary, place: content.value(for: .place) ?? "",
      groupSize: content.value(for: .groupSize), dateExpression: content.value(for: .dateExpression)
    )
  }

  public var calendarNotes: String {
    groupSize.map { "For \($0) people." } ?? ""
  }

  public var restaurantSearchURL: URL? {
    guard !place.isEmpty else { return nil }
    var components = URLComponents()
    components.scheme = "https"
    components.host = "www.google.com"
    components.path = "/maps/search/"
    components.queryItems = [
      URLQueryItem(name: "api", value: "1"),
      URLQueryItem(name: "query", value: "restaurants in \(place)"),
    ]
    return components.url
  }

  public var replyDraft: String? {
    guard !place.isEmpty else { return nil }
    return "Shall we confirm the date and time, then choose a restaurant in \(place)?"
  }

  public func calendarDraft(timeZoneIdentifier: String = TimeZone.current.identifier)
    -> CalendarDraft
  {
    CalendarDraft(
      title: title, location: place, timeZoneIdentifier: timeZoneIdentifier, notes: calendarNotes)
  }
}

extension ActionProposal {
  /// The repository additionally checks execution locks before calling this method.
  @discardableResult
  public mutating func refreshSourceContext(
    from previous: PlanContext, to current: PlanContext,
    now: Date = Date()
  ) -> Bool {
    guard previous != current, [.proposed, .validated, .awaitingApproval, .failed].contains(state)
    else { return false }

    switch payload {
    case .calendar(var draft):
      if lastReviewedRevision == nil && state == .proposed {
        draft = current.calendarDraft(timeZoneIdentifier: draft.timeZoneIdentifier)
      } else {
        // Legacy reviewed actions can derive this revision from their persisted approval state.
        lastReviewedRevision = lastReviewedRevision ?? revision
        // Reviewed event fields belong to the user. Replacing them requires an explicit UI action.
        draft.dateConfirmed = false
        if previous.dateExpression != current.dateExpression {
          draft.start = nil
          draft.end = nil
        }
      }
      payload = .calendar(draft)
    case .openURL(let url):
      guard previous.restaurantSearchURL == url, let updated = current.restaurantSearchURL,
        updated != url
      else { return false }
      payload = .openURL(updated)
    case .draftMessage(let text):
      guard previous.replyDraft == text, let updated = current.replyDraft, updated != text
      else { return false }
      payload = .draftMessage(updated)
    }
    state = .proposed
    revision += 1
    metadata.modifiedAt = now
    return true
  }
}

extension CaptureRecord {
  public var calendarActions: [ActionProposal] {
    actions.filter {
      if case .calendar = $0.payload { return true }
      return false
    }
  }

  public var pendingCalendarActions: [ActionProposal] {
    calendarActions.filter { ![.completed, .cancelled].contains($0.state) }
  }
}
