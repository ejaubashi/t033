# Initial engineering report

## Reviewed-plan milestone

The Swift implementation now carries corrected capture context through pending event proposals and generated place-based actions. Reviewed event fields remain user-owned, with an explicit replacement control. Context changes invalidate pending approval, relative date changes require new dates, and protected executions retain their snapshots. Spaces show plans, action states and associated source material, including multi-space membership.

The new PlanContext domain projection and optional lastReviewedRevision are exercised by 38 passing Swift tests on Linux. The core suite also passes on macOS, where the unsigned iOS Simulator build compiles both the SwiftUI app and Share Extension. Tests cover legacy payloads, repeated corrections, partial-write rollback, custom fields and links, stale approval, completed/indeterminate protection and multi-space membership. Native source/project checks and browser regression checks pass. The hosted preview mirrors this milestone with sample data and simulated integrations. Signing, real permissions, shared-container behavior and on-device acceptance remain pending. [Milestone validation](VALIDATION.md) · [Decision](Decisions/0004-reviewed-plan-context.md)

LAYER now has a native iOS project and a functional portable foundation for the first capture-to-calendar flow. The implementation is present in the checkout. Native compilation passes in CI. The full iOS acceptance milestone remains pending signed-device and runtime verification.

## Implemented increment

The SwiftUI app contains Today, Inbox, Spaces and Connect. It supports manual text and URL entry, explicit paste, persistent capture browsing, search, original-content details, editable entity/intent review, named spaces, retention preferences, deletion and redacted activity history. A shared semantic design system supplies adaptive colors, system typography, spacing, buttons, surfaces, notices and empty states.

The embedded Share Extension ingests supported selected text or one web URL into the common archive. The main app processes queued captures with a deterministic, provider-independent service. English and Italian meal-plan fixtures are explicitly labelled. Structured proposals lead to event review, confirmed external navigation or an editable reply draft.

The calendar coordinator validates saved revisions, obtains a transactional execution claim, enforces permission checks and persists receipts. It handles denial, retryable pre-write failures, cancellation, completed replay and indeterminate writes. The EventKit adapter requests write-only access and writes reviewed event fields on supported iOS runtimes.

## Architecture and decisions

The project uses Swift 6 and an iOS 17 baseline. Six implemented Swift package products separate core contracts, offline intelligence, SQLite persistence, action policy, native integrations and semantic design. SQLite uses an App Group location, actor-owned connections, WAL, foreign keys and transactions. Relational identities and typed Codable payloads support later migrations.

Dates remain unresolved until the user supplies exact event times. Inference cannot declare user confirmation or approve actions. The archive is local and excluded from backup in this milestone. Cloud inference, authentication and synchronization are deferred. The interface is initially English.

Consequential decisions are recorded as ADRs for native local-first architecture, calendar approval/recovery and shared SQLite. [Decisions](Decisions/0001-native-local-first.md) · [Calendar policy](Decisions/0002-calendar-approval.md) · [Shared storage](Decisions/0003-shared-sqlite.md)

## Build and tests

The portable package builds on Debian 13 with signed Swift 6.2.1. All 24 Swift Testing tests pass, including 17 parameterized unsafe-link cases, independent SQLite connections, concurrent approval claims, restart recovery, durable corrections and deletion. Project structure and iOS-target source syntax checks pass. The reusable bootstrap and its repeatability check completed successfully. The complete saved installation sequence was also executed successfully.

The iOS build script reports the missing Xcode prerequisite with exit status 2. SwiftUI, EventKit, Share Sheet activation, signing, protected shared containers, accessibility and device performance require an Apple runtime. The EventKit tests use a test double. [Validation and device checklist](VALIDATION.md)

## Privacy and security

Capture is explicit. Original provenance and uncertainty are preserved. Inference has no execution authority. Calendar writes require reviewed data and approval. The repository prevents concurrent replay and blocks uncertain external writes for reconciliation. Activity records omit captured text. Credentials and private provider keys are absent from this increment. Current production and legal assessments remain future work. [Security architecture](Security/PRIVACY_AND_SECURITY.md)

## Remaining work

The next milestone is a macOS build and signed iPhone acceptance pass, including real text/URL sharing, Calendar permission variants, restart/interruption recovery, accessibility and launch/capture profiling. Verify the current Apple references after network access is applied. Complete native acceptance before expanding the intelligence provider and evaluation corpus. [Roadmap](ROADMAP.md)

## Environment configuration

Cloud runtime preparation installs a verified Swift toolchain and authenticated SQLite packages in user-owned storage. The environment draft saves install_script and start_skill, plus network.allowed_domains additions for swift.org, www.swift.org and developer.apple.com. The running machine retains its earlier network policy, so the proposed documentation access awaits application through environment settings. Review and save the draft in environment settings, then publish the Cloud environment to make it reusable. A fresh task from a published snapshot remains a separate validation step.

## Repository structure and file inventory

Apps contains the application and extension. Packages/LayerKit contains core, intelligence, persistence, actions, integrations, design and tests. Config and Layer.xcodeproj define the native targets. Scripts provides Cloud setup and verification. Docs contains product scope, architecture, privacy, decisions, roadmap and validation. README.md provides entry-point instructions and AGENTS.md defines engineering conventions.

All files below were created in the initially empty repository. Existing user source files were absent.

Created 52 source, project, script and documentation files.

```text
.gitignore
AGENTS.md
Apps/LayerIOS/AppModel.swift
Apps/LayerIOS/CalendarReviewView.swift
Apps/LayerIOS/CaptureDetailView.swift
Apps/LayerIOS/ConnectView.swift
Apps/LayerIOS/Info.plist
Apps/LayerIOS/LayerApp.swift
Apps/LayerIOS/LayerIOS.entitlements
Apps/LayerIOS/ManualCaptureView.swift
Apps/LayerIOS/PrivacyInfo.xcprivacy
Apps/LayerIOS/RootView.swift
Apps/LayerIOS/SpacesView.swift
Apps/LayerShareExtension/Info.plist
Apps/LayerShareExtension/LayerShareExtension.entitlements
Apps/LayerShareExtension/PrivacyInfo.xcprivacy
Apps/LayerShareExtension/ShareViewController.swift
Config/Layer.xcconfig
Docs/Architecture/AI_ARCHITECTURE.md
Docs/Architecture/DATA_MODEL.md
Docs/Architecture/INTEGRATION_STRATEGY.md
Docs/Architecture/SYSTEM_ARCHITECTURE.md
Docs/Decisions/0001-native-local-first.md
Docs/Decisions/0002-calendar-approval.md
Docs/Decisions/0003-shared-sqlite.md
Docs/ENGINEERING_REPORT.md
Docs/Product/MVP_SCOPE.md
Docs/Product/PRODUCT_VISION.md
Docs/ROADMAP.md
Docs/Security/PRIVACY_AND_SECURITY.md
Docs/VALIDATION.md
Layer.xcodeproj/project.pbxproj
Layer.xcodeproj/xcshareddata/xcschemes/LAYER.xcscheme
Packages/LayerKit/Package.swift
Packages/LayerKit/Sources/CSQLite/module.modulemap
Packages/LayerKit/Sources/CSQLite/shim.h
Packages/LayerKit/Sources/LayerActions/CalendarActionCoordinator.swift
Packages/LayerKit/Sources/LayerCore/Contracts.swift
Packages/LayerKit/Sources/LayerCore/Domain.swift
Packages/LayerKit/Sources/LayerDesignSystem/LayerDesignSystem.swift
Packages/LayerKit/Sources/LayerIntegrations/EventKitCalendarAdapter.swift
Packages/LayerKit/Sources/LayerIntelligence/DeterministicIntelligence.swift
Packages/LayerKit/Sources/LayerIntelligence/DevelopmentFixtures.swift
Packages/LayerKit/Sources/LayerPersistence/SQLiteConnection.swift
Packages/LayerKit/Sources/LayerPersistence/SQLiteLayerRepository.swift
Packages/LayerKit/Sources/LayerPersistence/SharedStorage.swift
Packages/LayerKit/Tests/LayerKitTests/LayerKitTests.swift
README.md
Scripts/bootstrap_linux.sh
Scripts/build_ios.sh
Scripts/check_project.py
Scripts/test.sh
```
