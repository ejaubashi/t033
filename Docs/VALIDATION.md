# Validation record

## Reviewed-plan milestone

The Swift package passes 38 tests on Linux. The added coverage exercises captured-context projection, repeated corrections before event review, preservation of edited event fields, stale-approval rejection, date clarification, compatible decoding of earlier actions, immutable completed receipts, protected indeterminate execution, updates during execution, transactional rollback, custom-link/message preservation and multi-space membership.

The native project structure check and iOS-target source syntax parsing pass. The Validate native iOS workflow succeeds on GitHub's standard macOS 15 Intel runner. Its core-test step and unsigned iOS Simulator build both pass, compiling the SwiftUI app and Share Extension against the installed Apple SDK. The test launcher was corrected for macOS Bash's handling of empty arrays with nounset enabled. [Native validation run](https://github.com/ejaubashi/t033/actions/runs/47415460841)

Device permission, signing, protected App Group access, actual Share Sheet behavior, accessibility and performance remain subject to runtime acceptance checks. The browser preview uses simulated integrations.

The browser regression checks pass for corrected context in new drafts, preservation of custom event fields, explicit replacement, clearing dates after source-date changes, completed-event history, back-navigation through a Space and stale-form rejection. The existing navigation, capture, input escaping, permission simulation, appearance and responsive-layout checks also pass.

## Browser design preview

The standalone Preview directory provides an interactive interface concept using HTML, CSS and JavaScript. GitHub Pages publishes this directory through the Publish interface preview workflow. The site uses sample data, simulated Calendar actions and in-memory state within the browser tab.

Headless Chromium checks passed for all four destinations, Inbox search, text and URL capture, escaping of untrusted input, preservation of original content during review, workspace creation/assignment, approval invalidation after edits, simulated permission denial and success, completed-action replay prevention, light/dark appearance and sample-data reset. Viewports at 320, 390, 768 and 1440 pixels passed horizontal-overflow checks. The browser reported zero JavaScript runtime errors and zero external data requests.

The deployment workflow also checks the published HTML, stylesheet and script over HTTPS. This preview demonstrates the interface and simulated interactions. Native-runtime validation remains covered by the checklist below.

Recorded on 4 December 2026 for the initial working tree. The repository began with an unborn branch and an empty remote. Validation covers the files in this checkout.

## Verified Cloud environment

The machine is Debian 13 on x86_64. The installed toolchain is Swift 6.2.1, obtained from the official Swift release host. Its detached signature was verified with the Swift 6.x release key from the pinned official swiftlang website repository. The checked fingerprint is 52BB7E3DE28A71BE22EC05FFEF80A866B47A981F. SQLite development files and its runtime were extracted from Debian packages authenticated by the signed trixie index into /workspace/toolchains/sysroot.

Scripts/bootstrap_linux.sh completed successfully and was rerun successfully. The repeated run reused the verified Swift installation and refreshed the signed SQLite prerequisites. Cache directories are user-owned. TLS and package/artifact verification remain enabled.

## Executed checks

| Check | Result |
| --- | --- |
| Scripts/test.sh | Pass, portable debug build and 24 Swift Testing tests, zero failures |
| Parameterized URL validation | Pass, 17 unsafe-URL cases within the suite |
| python3 Scripts/check_project.py | Pass, 16 referenced files, two native targets, package references, scheme, App Group and embedded extension wiring |
| Swift frontend syntax parsing with an arm64 iOS 17 target | Pass for app, extension, EventKit, design-system and shared-storage sources |
| Bash syntax validation of each shell script | Pass |
| Scripts/build_ios.sh | Blocked with exit status 2 because xcodebuild and an Apple SDK are unavailable |

Swift Testing reports the 24 executed tests separately from the empty XCTest compatibility runner. The suite includes capture validation, unknown provenance, public-link handling, English/Italian extraction, date clarification, inferred-intent boundaries, calendar validation, SQLite reopen, processing recovery/retry, durable corrections, revision checks, approval cancellation, permission denial, safe pre-write failure, receipt reuse, concurrent execution claims, uncertain writes, interrupted execution, deletion locking, workspace joins, cascading deletion and forward-schema rejection.

CalendarDouble is a test adapter. Its results validate orchestration and repository policies. The iOS EventKit adapter, SwiftUI rendering, actual App Group container access and Share Sheet are pending native execution. Syntax parsing and project structure checks establish those narrower properties.

## Native acceptance to execute on macOS and iPhone

1. Select Xcode 16 or later with an installed iOS SDK and confirm the current SDK declarations for EventKit and App Groups.
2. Set the development team and unique identifiers, register the common App Group and build both targets with the LAYER scheme.
3. Capture manual text and a URL, terminate the app, relaunch it and verify the same originals, statuses and workspace memberships.
4. Share a text selection and URL from Safari, Notes and compatible messaging apps. Confirm that unsupported payloads show a fallback and source identity stays unknown when unavailable.
5. Review the Milan fixture, correct the place and group size, select an exact Saturday and time zone, save the event revision and approve it.
6. Exercise permission grant, denial, restrictions, a missing writable default calendar, Settings revocation and a second approval after a pre-write failure.
7. Interrupt execution around the external write and verify that the action stays locked for reconciliation. Confirm that completed actions return their prior receipt.
8. Delete captures and all data, verify archive removal and inspect the separate Calendar event behavior. Check retention on launch and refresh.
9. Inspect light/dark mode, VoiceOver order/labels, accessibility Dynamic Type sizes, landscape, iPad and system Reduce Motion settings.
10. Measure launch, capture, processing, memory and energy on supported devices before setting performance targets.

## Known limitations

The interpreter uses a small literal vocabulary and two labelled development fixtures. It preserves relative dates and requires exact dates from the user. IPv6 literal links and noncanonical numeric hosts are rejected by the initial URL filter. Additional languages, source types, automatic relationship discovery, synchronization, reminders and model providers are later work.

Current Apple documentation requests were blocked by the Cloud network policy. Required domain additions were saved to the environment draft. Documentation/API verification remains pending until that access is applied or an Apple machine is available.

Device performance measurements, native compilation, real Calendar writes, accessibility audit, legal assessment and App Store review remain outstanding. Cloud snapshot publication and validation in a new task also remain outstanding.
