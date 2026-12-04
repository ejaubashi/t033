# ADR 0003 · App Group SQLite archive

Accepted for the initial increment on 4 December 2026.

The app and extension use the same App Group SQLite database. Each process owns an actor-backed connection. WAL, a busy timeout, full synchronous commits and immediate transactions coordinate ingestion and durable state changes. Prepared statements bind all payload values.

The schema combines relational identities, foreign keys and query columns with typed JSON payloads. Captures own interpretations, entities, actions, executions, jobs and activity history. Workspace membership uses an explicit join table. Entity relationships have a reserved foreign-key-backed table for future graph work.

Migration is controlled by user_version. Newer unsupported schemas fail visibly. The archive is device-local and uses hard deletion with cascading cleanup. A later synchronization increment must introduce tombstones, conflict resolution and appropriate retention through migrations.

The archive uses iOS data protection after first unlock and is excluded from backup for this milestone. Device validation must confirm that the extension and app can access the same protected directory under the intended signing configuration.
