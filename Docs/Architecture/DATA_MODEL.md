# Data model

CapturedItem, ProcessedContent, ExtractedEntity, UserIntent, ActionProposal and Workspace use RecordMetadata with UUIDs, schema version 1 and creation/modification timestamps. Jobs, executions, receipts and audit events carry their own identifiers and relevant timestamps under the database schema version. Captured payloads are immutable. Processing, review, intent confirmation and action transitions update their owning records. Dates are encoded by Foundation's Codable representation and calendar drafts carry a named time zone.

## Typed records

| Type | Responsibility |
| --- | --- |
| CapturedItem | Original text or URL, capture time, content kind, source and processing state |
| ContentSource | Manual, clipboard, extension, fixture or unknown origin, with optional known application and URL |
| ProcessedContent | Versioned processor result, entities, intention, clarification and review timestamp |
| ExtractedEntity | Typed value, confidence, confirmation and original evidence |
| EntityRelationship | Typed representation of source-backed entity links for later graph operations |
| UserIntent | Inferred or user-confirmed meal, visit or review objective |
| ActionProposal | Typed payload, captured-item reference, state and review revision |
| ActionExecution | Approval time, approved revision, attempt count, execution status, error category and receipt |
| ExecutionReceipt | Action identity, external event identifier, integration and completion time |
| Workspace | Persistent objective name and identity |
| Integration | Runtime capability and real authorization description |
| PermissionGrant | Time-stamped OS authorization observation |
| ProcessingJob | Durable queued, processing, completed or failed processing state and attempt count |
| AuditEvent | Event category, subject identity and timestamp, excluding captured content |

Integration and PermissionGrant are capability/observation contracts. The EventKit adapter reads live OS authorization. Those records do not grant permission to execute. EntityRelationship and its table establish the schema direction. Automated relationship discovery is deferred.

PlanContext is a computed projection of the current event-relevant capture fields. ActionProposal also carries an optional lastReviewedRevision. Its absence is supported for older payloads. Review updates the marker, and source changes advance the action revision independently. The marker preserves user-owned event fields across repeated source corrections. Original content and completed receipts remain separate immutable evidence.

## Relational archive

SQLite PRAGMA user_version owns the storage schema. The initial migration creates captures, processed results, entities, relationships, actions, executions, jobs, workspaces, workspace_items and audit. Primary and foreign keys enforce identities and ownership. JSON payloads retain the typed Codable representations. Relational columns support capture ordering, entity kinds, action ownership and workspace joins.

The executions table has a unique action_id primary key. Immediate transactions claim an action across independent database connections. The latest execution snapshot keeps the current attempt count, approval revision, status and receipt. Audit events record approval and outcome transitions for each attempt. A later historical execution ledger can retain separate attempt records when user-visible reconciliation expands.

Capture deletion cascades through results, entities, associated relationships, jobs, actions, executions, workspace membership and content-associated audit history. Workspace deletion preserves the captures. Delete-all also clears spaces and activity. Deletion is blocked while an action is actively executing. A WAL checkpoint and SQLite secure deletion reduce remaining local copies. Flash-level erasure cannot be guaranteed by an application.

## Evolution and retention

Unknown newer database versions are rejected visibly. Future changes require forward migrations, backup/error handling and tests against earlier data. Future synchronization must add tombstones and conflict resolution through an explicit migration. This local-only milestone uses hard deletion.

Retention is user-selected as indefinite, 30 days or 90 days. The main app applies it on launch and refresh using capture timestamps, with active executions protected. Expiration uses elapsed days. System Calendar events are managed separately after successful creation.
