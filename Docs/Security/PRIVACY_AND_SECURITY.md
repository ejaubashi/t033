# Privacy and security

This increment stores user-selected information locally. It uses no analytics SDK, cloud inference, account system or embedded provider credential. Calendar receives the reviewed event fields after approval. An external URL opens only after the user confirms its destination.

## Data handling

The app and extension share a dedicated App Group directory. The directory and targets use iOS data protection until first user authentication, supporting extension access after device unlock. The archive is excluded from device backup in this milestone. Original payloads, derived entities and execution receipts reside in the same archive.

SQLite uses foreign keys, prepared statements, WAL, full synchronous commits, a busy timeout and secure_delete. The user can delete individual captures or all data, and select 30-day, 90-day or indefinite retention. The app checkpoints WAL after deletion. Device storage controllers and filesystem snapshots limit forensic-erasure guarantees.

Activity history records identifiers, transition categories and timestamps. It contains no copied message text or raw provider output. Runtime errors presented to users avoid raw SQLite parameters and paths. Capture input is capped at 64 KB, and outgoing event title, location, notes and duration have bounded validation.

## Trust boundaries

| Boundary | Enforcement |
| --- | --- |
| External content → interpreter | Bounded literal rules and typed result validation |
| Interpretation → proposed action | Explicit proposal states, with inferred intention retained |
| Edited event → execution | Saved revision, exact date confirmation and explicit approval |
| Action → EventKit | Live OS authorization, minimal write-only request and writable calendar check |
| Concurrent execution → side effect | Unique action execution row and immediate SQLite transaction |
| Interrupted or uncertain write → retry | Durable indeterminate state and blocked replay |
| URL → external navigation | HTTP/HTTPS filter, credential/private-address checks and visible user confirmation |

The URL filter performs syntactic validation without DNS resolution or page inspection. Redirect destinations and site content are controlled by the external browser or application. LAYER performs no automatic network retrieval in this increment.

## Permissions and credentials

Connect reflects the current EventKit authorization observation. OS Settings provides permission revocation. Deleting the local archive leaves system-managed Calendar events under the user's control. Their removal occurs in Calendar. A future adapter that stores credentials must use Keychain for client-appropriate secrets and an authenticated backend for private provider keys.

No passive clipboard reads, private-message access, hidden media retrieval, screen monitoring or undocumented integrations are implemented. The user-triggered PasteButton and Share Sheet are the capture boundaries.

## Production assessment

Real-device entitlement, data-protection, permission, deletion and recovery tests remain required. Add App Store privacy review, accessibility assessment, threat modeling, dependency review and a documented legal assessment before production distribution. Imported third-party personal information needs product retention and legal review. GDPR compliance has not been assessed.
