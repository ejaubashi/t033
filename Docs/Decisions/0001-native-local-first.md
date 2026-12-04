# ADR 0001 · Native local-first foundation

Accepted for the initial increment on 4 December 2026.

LAYER begins as a SwiftUI iOS 17 application with an embedded Share Extension and a local Swift package. Swift 6 domain and storage code also runs on Linux and macOS. System SQLite provides persistence with no third-party runtime dependencies.

Native platform integration is central to capture and permission-aware actions. The chosen package boundaries keep Foundation-only use cases independently testable. A single package owns several purposeful targets to reduce project administration while preserving explicit dependencies.

The Linux Cloud machine supports portable builds and tests. Apple-runtime capabilities require a macOS/Xcode validation pass and device signing. This separation is recorded in the acceptance evidence. Future model providers and optional synchronization enter through existing contracts when product scope requires them.
