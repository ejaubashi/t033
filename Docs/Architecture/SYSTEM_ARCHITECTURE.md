# System architecture

The SwiftUI app composes feature screens, a repository, a capture pipeline, an intelligence service and a calendar coordinator. Native adapters remain at the platform boundary. The Share Extension links only the core, persistence and design-system products.

```mermaid
flowchart TD
  Manual[Manual input and explicit paste] --> App[SwiftUI application]
  Share[iOS Share Extension] --> Store[App Group SQLite archive]
  App --> Pipeline[CapturePipeline]
  Pipeline --> Interpreter[IntelligenceService]
  Pipeline --> Store
  App --> Review[Information and event review]
  Review --> Coordinator[CalendarActionCoordinator]
  Coordinator --> Claim[Transactional approval claim]
  Claim --> Store
  Coordinator --> Permission[OS permission check]
  Permission --> Adapter[EventKitCalendarAdapter]
  Adapter --> Calendar[iOS Calendar]
  Coordinator --> Receipt[Durable execution receipt]
  Receipt --> Store
```

## Dependency boundaries

LayerCore contains Codable and Sendable domain values, repository and inference protocols, URL validation and the capture use case. LayerIntelligence implements offline rules and explicitly requested fixtures. LayerPersistence implements the repository using system SQLite. LayerActions depends on core contracts and owns deterministic execution coordination. LayerIntegrations depends on core and actions and supplies the iOS-only EventKit adapter. LayerDesignSystem supplies shared adaptive SwiftUI foundations.

The app's observable, main-actor AppModel composes these services. Storage is opened in a detached startup task. SQLite operations are serialized by the repository actor. WAL, busy timeouts and immediate transactions coordinate the separate extension and main-app connections. Inference occurs through an asynchronous service boundary. EventKit remains confined to the main actor.

## Capture lifecycle

Capture validates size and content kind, then atomically writes the original item and queued job. The extension finishes after durable ingestion. Opening or refreshing the app claims queued captures, interprets them and atomically persists the structured result, entities, proposals and completed job. A processing failure leaves the original and a retryable state. Startup recovers interrupted processing for another attempt.

Review edits the interpretation while keeping the original payload and evidence. Event drafts use their own saved revision. The user must save valid details and activate the explicit approval control. The coordinator atomically claims that revision before any integration call.

Review also refreshes eligible source-derived proposals within the same transaction. PlanContext supplies event defaults and generated place-based suggestions. Reviewed calendar fields remain user-owned, with an explicit replacement control in the event review interface. Changed context invalidates pending approval. Changed date expressions require exact dates to be chosen again. Spaces present plans and source material from explicit membership, including captures shared across multiple spaces.

## Failure semantics

Known pre-write failures, such as denied permission, can be retried after another explicit approval. Completed actions return their existing receipt. A write that cannot be confirmed, or an execution interrupted by process termination, becomes indeterminate and blocks replay. The first release requires manual Calendar reconciliation for that case.

The main app has one scene and performs startup recovery once per process. The extension never performs processing or action execution. An added secondary executable that processes jobs or executes actions would require owner leases and a revised recovery policy.

## Future boundaries

Backend synchronization, model inference, semantic retrieval and further integrations can implement the existing protocol boundaries. A backend will need authenticated requests, object retention, row-level authorization, job ownership and audit semantics. Supabase is a possible PostgreSQL and storage starting point once synchronization is in scope. This increment uses the system SQLite library and native frameworks exclusively.
