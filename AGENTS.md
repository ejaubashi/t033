# Engineering instructions

LAYER is a native iOS-first, local-first personal intelligence platform. Read README.md, Docs/Product/MVP_SCOPE.md and Docs/Architecture/SYSTEM_ARCHITECTURE.md before changing behavior.

Use the existing checkout. Each Cloud task is isolated. Create additional worktrees only on an explicit user request. Preserve existing user edits and keep generated archives, build artifacts, signing files and credentials out of Git.

## Boundaries

- Use Swift 6, SwiftUI, structured concurrency and the local LayerKit package. Keep domain logic independent of UIKit, SwiftUI and EventKit.
- Keep application use cases, the repository contract, inference and integration execution separate. Add modules when they have real responsibilities and implementations.
- Treat captured text, metadata and future model outputs as untrusted input. Deterministic application policy owns authorization.
- Preserve original content and source uncertainty. Inferred intentions stay inferred until the user confirms them. Relative dates require clarification.
- Execute external actions only through the explicit approval flow. Preserve revision checks, transactional execution claims, durable receipts and the indeterminate-write lock.
- Use documented platform APIs and explicit imports. Request the minimum useful permissions. URL sharing conveys access only to the URL payload supplied by the source.
- Keep app and extension on the same App Group. The extension only ingests supported text or one URL. Processing and action execution belong in the main app.
- Use the semantic design system, native controls, scalable system typography, descriptive accessibility labels and system appearance. Honor Reduce Motion when introducing animation.
- Use prepared SQLite statements, versioned migrations, foreign keys and transactions. Handle older schemas deliberately. A new schema version needs migration and regression coverage.
- Keep captured content and credentials out of logs. Declare credentials securely through future backend configuration as needed.

## Validation

Run Scripts/test.sh and python3 Scripts/check_project.py. These checks cover portable behavior and project structure. Run Scripts/build_ios.sh on macOS and verify the Share Sheet, EventKit permission paths, VoiceOver, Dynamic Type and both appearances on Apple runtimes when changing those features. Preserve actual runner exit codes and report Swift Testing's executed test count.

Add regression tests for changed domain or persistence invariants. Test doubles validate orchestration. Device results validate the EventKit adapter. Keep those claims precise in Docs/VALIDATION.md.

Document consequential decisions in Docs/Decisions and update the scope and validation record with the implementation. Keep future proposals distinct from delivered behavior.

## Milestone delivery

Implement each milestone in the Swift project and mirror its visible behavior in the browser preview. Publish and verify the updated preview after completing the milestone, then share https://ejaubashi.github.io/t033/ for user review. The user reviews progress in a browser and has limited local disk space. Keep the preview accessible directly from its hosted URL. Identify its sample data and simulated integrations explicitly.
