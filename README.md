# LAYER

The intelligence between your apps.

## View the interface

[Open the interactive browser preview](https://ejaubashi.github.io/t033/)

Explore Today, Inbox, Spaces and Connect, capture sample text, edit an interpretation and try the calendar approval flow directly in your browser. The preview uses sample data and simulated Calendar actions. Anything you type stays in memory within the current browser tab. It uses standard HTML, CSS and JavaScript with system fonts.

The current milestone connects corrected capture context to proposed actions and Space overviews. Previously reviewed event fields remain editable and can be replaced explicitly using Use captured details. Exact event dates require confirmation. Native project changes are checked by the Validate native iOS workflow on GitHub's macOS runners, while each visible milestone is reflected in the browser preview.

LAYER is a native iOS personal intelligence platform. This first increment captures text and web links, preserves their provenance, offers a bounded offline interpretation, and lets the user review and approve a calendar event. The archive is local to the device.

## Run on iOS

Use macOS, Xcode 16 or later with Swift 6 and an iOS SDK, and an iOS 17 or later device or simulator. Open Layer.xcodeproj and select the shared LAYER scheme. The project includes the application, the embedded Share Extension, and a local Swift package. Package resolution requires no third-party dependencies.

For device installation, create Config/Local.xcconfig with your own identifiers and development team.

```xcconfig
LAYER_BUNDLE_IDENTIFIER = com.yourcompany.layer
LAYER_APP_GROUP_IDENTIFIER = group.com.yourcompany.layer
DEVELOPMENT_TEAM = YOUR_TEAM_ID
```

Register that App Group in your Apple Developer account and enable the same group for both targets. The extension identifier derives from the application identifier with the .share suffix. A team with App Groups entitlement support is required for device verification. Local.xcconfig is ignored by Git.

Build the simulator application from a macOS terminal with the provided script.

```sh
./Scripts/build_ios.sh
```

Run the app from Xcode to exercise system permissions and the Share Sheet. Shared storage initialization reports a visible error if the App Group is unavailable. Initial screens are empty. Use New capture → Load Milan example to add an explicitly labelled fixture.

## Try the first flow

1. In Inbox, tap Capture and paste the Milan message, enter your own text, or choose Web link.
2. Save it, open the capture, and review the original source and extracted information.
3. Edit the interpretation and optionally confirm the inferred intention.
4. Open Create calendar event, edit the event details, choose the exact dates and time zone, and confirm them.
5. Save reviewed details, then tap Approve & add to Calendar. Accept or deny the iOS permission request.
6. Inspect the result and local activity history. A completed action returns its saved receipt on repeated execution.
7. Terminate and reopen the application to inspect persistence. Share a plain-text selection or one public web URL from another app and open LAYER to process the saved item.

The deterministic interpreter recognizes a limited set of city names, English and Italian weekday expressions, and explicit group sizes. Relative dates require user input. Links are stored without fetching page content or social media. The calendar write result requires device validation.

## Test the portable components

On macOS with Swift 6, run the test script from the repository. The system SQLite library supplies the persistence dependency.

```sh
./Scripts/test.sh
python3 Scripts/check_project.py
```

On the Debian x86_64 Cloud machine, prepare the signed Swift 6.2.1 toolchain and SQLite in user-owned storage, then run the same checks.

```sh
./Scripts/bootstrap_linux.sh
./Scripts/test.sh
python3 Scripts/check_project.py
```

The Linux bootstrap requires curl, GnuPG, the Debian archive keyring, APT, dpkg-deb, and standard C runtime development files. The selected Cloud image provides these. Toolchains default to /workspace/toolchains. LAYER_TOOLCHAINS_DIR and LAYER_CACHE_DIR can override local storage locations. LAYER_BUILD_JOBS defaults to four. Installation preserves TLS, release-signature and Debian package verification.

Linux can build and exercise the Foundation domain, deterministic intelligence, SQLite archive and action coordinator. SwiftUI, EventKit, App Group entitlements and the Share Sheet need an Apple SDK and runtime. See the validation record for exact results and pending device checks. [Validation](Docs/VALIDATION.md)

## Repository

```text
Apps/LayerIOS/                 SwiftUI app and feature screens
Apps/LayerShareExtension/      Explicit text and URL ingestion
Packages/LayerKit/Sources/
  LayerCore/                  Domain, contracts, capture pipeline
  LayerIntelligence/          Offline rules and labelled development fixtures
  LayerPersistence/           SQLite archive and App Group path
  LayerActions/               Calendar approval and execution coordination
  LayerIntegrations/          iOS EventKit adapter
  LayerDesignSystem/          Adaptive semantic SwiftUI foundations
  CSQLite/                    System SQLite module
Packages/LayerKit/Tests/       Swift Testing domain and integration tests
Config/                       Shared Xcode settings
Layer.xcodeproj/              App, extension and shared scheme
Scripts/                      Reproducible installation, tests and build checks
Docs/                         Product, architecture, decisions and validation
```

Architecture and integration boundaries are documented alongside the initial scope and roadmap. [System architecture](Docs/Architecture/SYSTEM_ARCHITECTURE.md) · [MVP scope](Docs/Product/MVP_SCOPE.md) · [Roadmap](Docs/ROADMAP.md)
