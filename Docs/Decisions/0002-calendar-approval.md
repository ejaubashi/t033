# ADR 0002 · Reviewed calendar writes and conservative recovery

Accepted for the initial increment on 4 December 2026.

The initial external action creates a Calendar event using EventKit's write-only access. The user edits a CalendarDraft, saves a valid revision and explicitly approves that revision. The repository claims execution under an immediate transaction before the coordinator calls the adapter.

Successful execution persists the external event identifier and completion receipt. Repeated calls return the stored receipt. Known pre-write failures allow a new explicit approval. Save uncertainty or process interruption locks the action as indeterminate and directs the user to inspect Calendar.

An external Calendar write and local SQLite commit cannot share a transaction. Write-only access also limits reconciliation queries. This implementation favors preventing replay after an uncertain result. Automated recovery with stronger reconciliation and user-visible resolution belongs to a later action-orchestration increment.

The initial app has one main process responsible for execution. Additional execution workers require ownership leases and a revised recovery protocol. OS permission and deterministic policy remain independent of inference providers.
