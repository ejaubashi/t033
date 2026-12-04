# Initial milestone

The implemented scope is Phase 0 and the smallest text-and-URL Phase 1 flow. It targets iOS 17 or later with Swift 6 and provides a portable core testable on Linux and macOS.

## Delivered behavior

- Today surfaces recent captures and pending reviews. Inbox provides persisted capture browsing, search, details and deletion.
- Manual input and explicit paste preserve the original payload, timestamp, content kind and known provenance.
- The Share Extension accepts one supplied plain-text or URL provider, writes the shared archive and asks the user to open LAYER for processing.
- The deterministic service recognizes bounded English and Italian meal-plan information and offers structured calendar, restaurant-search and reply-draft suggestions.
- The review interface supports editing entity values and summaries, and explicit intention confirmation. Calendar details have their own independent review and revision.
- Spaces persist objective names and capture membership. Their captures expose the associated intentions and proposed actions.
- Connect reports actual Calendar authorization, explains capture capabilities, offers retention settings and deletion, and displays redacted activity history.
- Calendar action execution checks persisted approval revisions, requests write-only authorization, validates event details and saves a receipt. Repeated completed execution returns that receipt. Uncertain execution is locked for manual reconciliation.
- Reviewed capture context now follows through to event proposals, restaurant-search suggestions and reply drafts. User-reviewed event fields are preserved until explicitly replaced. Spaces expose their plans, action states and associated source material.

## Acceptance evidence

| Criterion | Evidence in this environment | Remaining verification |
| --- | --- | --- |
| Manual text and URL ingestion | Domain validation tests pass, SwiftUI entry implemented | Exercise native form and explicit paste |
| Durable Inbox | SQLite reopen tests pass | Terminate and relaunch the iOS app |
| External sharing | Source, activation rules, embedded target and common App Group wired | Signed installation and share from supported source apps |
| Structured detail and correction | Interpreter and durable review tests pass | Native navigation and editing |
| Date and intention ambiguity | Tests preserve relative expression and inferred intent | User comprehension and time-zone UI |
| Reviewed calendar action | Revision, permission and coordinator tests pass with a test double | Real EventKit success, denial, restrictions and missing calendar |
| Duplicate prevention | Independent-connection concurrency, receipt and crash-recovery tests pass | Device interruption scenarios |
| Adaptive interface | Semantic light/dark tokens and native scalable controls implemented | Appearance, VoiceOver and accessibility sizes on iOS |

The full iOS milestone remains pending Apple-runtime verification. The Cloud machine supports ongoing core development and testing. [Validation](../VALIDATION.md)

## Scope limits

The interpreter has a small explicit vocabulary. It preserves unrecognized content for review. Sharing a URL does not initiate a network fetch. File, image, audio, multiple-attachment ingestion and automatic reminders are deferred. Restaurant search opens a confirmed browser or Maps URL. Reply drafting requires the user to copy and send the draft. Spaces currently use explicit membership.

The interface language is English. Italian recognition covers the documented example patterns. Localization and broader language coverage belong to subsequent increments.
