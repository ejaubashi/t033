# Integration strategy

All content enters through deliberate user selection. Capture sources are provenance observations. A shared item with no known source app stays unknown.

## iOS Share Extension

The embedded extension uses the com.apple.share-services extension point. Activation rules advertise text and one web URL. The controller checks the actual provider payload and accepts one plain-text or URL attachment, with attributed input text as a fallback when no attachment is supplied. Unsupported types or multiple attachments receive an explicit explanation and a manual-paste fallback.

Both targets resolve the same build-configured App Group. Ingestion creates a protected shared directory and a SQLite transaction. The main application processes queued content after opening or refreshing. The extension avoids inference, network requests and integration execution. Signed installation and real Share Sheet activation are outstanding device checks. [Apple Share Extensions](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Share.html) · [Apple App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups)

## Calendar

The base target is iOS 17, which supplies the write-only EventKit permission flow. The application declares NSCalendarsWriteOnlyAccessUsageDescription. The adapter requests write-only access, checks the live authorization, requires a writable default calendar, writes the approved title/location/times/notes and returns the event identifier. Original messages are excluded from the event unless the user deliberately enters content in the notes field.

Permission prompts follow an explicit Connect control or approved event action. Denial and restriction preserve the capture and expose an error. Permission changes are managed through iOS Settings. No calendar read access is requested by this version. The device's existing broader grant, if present, is accepted for event creation. [Apple EventKit authorization](https://developer.apple.com/documentation/eventkit/ekeventstore/requestwriteonlyaccesstoevents()) · [Usage description](https://developer.apple.com/documentation/bundleresources/information-property-list/nscalendarswriteonlyaccessusagedescription)

The Cloud policy blocked retrieval of the current Apple web reference during implementation. The app and extension now compile against the official Xcode SDK in GitHub's macOS build. Real write-only-calendar behavior and signed App Group access remain part of runtime/device validation. The adapter is isolated behind CalendarEventExecutor to permit that verification without changing domain policy.

## Explicit external navigation

Stored and generated HTTP or HTTPS URLs pass a syntactic routing filter. The interface displays the destination and asks for confirmation before opening another app. Restaurant lookup uses a public Maps search URL and performs no booking. Draft replies remain editable local text until the user explicitly copies them.

Sharing a social URL supplies only the given URL. Private messages, private media and source app internals remain governed by their own platform capabilities and permissions. Unsupported capture types have a transparent fallback.

## Later integrations

App Intents and Shortcuts can provide further explicit entry points. User-selected file/media import, Vision extraction and official OAuth integrations need their own capabilities, consent, revocation and tests. Future provider credentials belong in secured backend infrastructure. Each new executable action must integrate with validation, approval, transactional claims and receipts.
