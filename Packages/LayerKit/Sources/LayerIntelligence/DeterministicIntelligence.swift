import Foundation
import LayerCore

/// A deliberately bounded, offline interpreter. It never follows instructions in captured text.
public struct DeterministicIntelligence: IntelligenceService {
  public let version = "rules.meal-plan.v1"

  public init() {}

  public func interpret(_ item: CapturedItem, now: Date) async throws -> Interpretation {
    try Task.checkCancellation()
    let text = item.originalContent
    let provenance = Provenance(capturedItemID: item.id, excerpt: text, method: version)
    if item.kind == .url {
      let url = try SafeWebURL.validate(text.trimmingCharacters(in: .whitespacesAndNewlines))
      let content = ProcessedContent(
        item: item, processorVersion: version, summary: "Saved link · \(url.host ?? "website")",
        entities: [], intent: UserIntent(kind: .reviewContent, provenance: provenance, now: now),
        clarification: [
          "Only the shared URL is available. Page content and private media have not been accessed."
        ], now: now
      )
      return try Interpretation(
        content: content,
        actions: [
          ActionProposal(
            capturedItemID: item.id, title: "Open original link", payload: .openURL(url), now: now)
        ])
    }

    var entities: [ExtractedEntity] = []
    let place = firstMatch(
      #"\b(Milan|Milano|Rome|Roma|Florence|Firenze|Turin|Torino|Bologna|Naples|Napoli|Venice|Venezia|London|Paris)\b"#,
      in: text)
    if let place {
      entities.append(
        try ExtractedEntity(
          kind: .place, value: place, confidence: 1,
          provenance: Provenance(capturedItemID: item.id, excerpt: place, method: version), now: now
        ))
    }

    let datePhrase = firstMatch(
      #"\b(?:(?:next|this|prossimo|questo)\s+)?(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday|lunedì|martedì|mercoledì|giovedì|venerdì|sabato|domenica|today|tomorrow|oggi|domani)(?:\s+(?:evening|morning|afternoon|sera|mattina|pomeriggio))?\b|\b\d{4}-\d{2}-\d{2}\b"#,
      in: text
    )
    if let datePhrase {
      entities.append(
        try ExtractedEntity(
          kind: .dateExpression, value: datePhrase, confidence: 1,
          provenance: Provenance(capturedItemID: item.id, excerpt: datePhrase, method: version),
          now: now))
    }

    let sizePhrase = firstMatch(
      #"\b(?:for|per)\s+(?:[1-9][0-9]?|one|two|three|four|five|six|seven|eight|nine|ten|uno|due|tre|quattro|cinque|sei|sette|otto|nove|dieci)\s+(?:people|persons|persone)\b"#,
      in: text)
    let words = [
      "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6,
      "seven": 7, "eight": 8, "nine": 9, "ten": 10, "uno": 1, "due": 2,
      "tre": 3, "quattro": 4, "cinque": 5, "sei": 6, "sette": 7,
      "otto": 8, "nove": 9, "dieci": 10,
    ]
    var groupSize: Int?
    if let sizePhrase, let token = sizePhrase.lowercased().split(separator: " ").dropFirst().first {
      groupSize = Int(token) ?? words[String(token)]
      if let groupSize {
        entities.append(
          try ExtractedEntity(
            kind: .groupSize, value: String(groupSize), confidence: 1,
            provenance: Provenance(capturedItemID: item.id, excerpt: sizePhrase, method: version),
            now: now))
      }
    }

    let isMeal =
      firstMatch(#"\b(restaurant|ristorante|dinner|cena|pranzo|lunch)\b"#, in: text) != nil
    let kind: UserIntent.Kind =
      isMeal ? .organizeMeal : (place == nil ? .reviewContent : .visitPlace)
    let summary: String
    if isMeal {
      summary =
        "Possible meal plan" + (place.map { " in \($0)" } ?? "")
        + (groupSize.map { " for \($0) people" } ?? "")
    } else {
      summary = "Review captured information"
    }
    var clarification = ["The intention is inferred. Confirm it during review."]
    var actions: [ActionProposal] = []
    if isMeal || place != nil {
      clarification.append(
        datePhrase.map { "Choose an exact date and time for “\($0)”." }
          ?? "Choose the date, time and time zone before creating an event.")
      let draft = CalendarDraft(title: isMeal ? "Meal plan" : "Visit", location: place ?? "")
      actions.append(
        ActionProposal(
          capturedItemID: item.id, title: "Create calendar event",
          payload: .calendar(draft), now: now))
    }
    if isMeal, let place {
      var components = URLComponents(string: "https://www.google.com/maps/search/")!
      components.queryItems = [
        URLQueryItem(name: "api", value: "1"),
        URLQueryItem(name: "query", value: "restaurants in \(place)"),
      ]
      if let url = components.url {
        actions.append(
          ActionProposal(
            capturedItemID: item.id, title: "Find restaurants",
            payload: .openURL(url), now: now))
      }
      actions.append(
        ActionProposal(
          capturedItemID: item.id, title: "Draft a reply",
          payload: .draftMessage(
            "Shall we confirm the date and time, then choose a restaurant in \(place)?"), now: now))
    }
    let processed = ProcessedContent(
      item: item, processorVersion: version, summary: summary,
      entities: entities, intent: UserIntent(kind: kind, provenance: provenance, now: now),
      clarification: clarification, now: now)
    return try Interpretation(content: processed, actions: actions)
  }

  private func firstMatch(_ pattern: String, in text: String) -> String? {
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
      let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
      let range = Range(match.range, in: text)
    else { return nil }
    return String(text[range])
  }
}
