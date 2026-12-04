# ADR 0004 · Reviewed context and event ownership

Accepted for the reviewed-plan milestone on 4 December 2026.

PlanContext projects the current capture interpretation into a proposed event title, place, group-size note and unresolved date expression. It is computed from stored content and carries no permission or execution authority.

Capture corrections and updates to eligible action proposals commit in one SQLite transaction. Unreviewed calendar proposals follow corrected values. Generated restaurant searches and reply drafts follow corrected places when their existing payload still matches the previous generated value. Custom links and messages retain their own payloads.

An optional lastReviewedRevision on ActionProposal records ownership of reviewed calendar fields. Previously stored approval states provide their known revision when this field is absent. Repeated capture corrections continue refreshing proposals that have never been reviewed. The database schema remains version 1 because the additional Codable field is optional and existing payloads decode successfully.

After calendar review, the user owns the event fields. Capture corrections invalidate the saved approval and date confirmation while preserving title, location, notes and time zone. A changed date expression clears the previously selected dates for clarification. The event review screen displays the latest captured context and offers an explicit Use captured details control.

Executing, completed, cancelled and indeterminate actions keep their protected snapshots. Editing a capture cannot unlock an uncertain write or alter a completed event receipt. An intention-confirmation change with identical event context preserves its valid review.

Spaces show their plans, pending actions and other source material. Explicit membership supports a capture in multiple spaces. The browser preview mirrors the visible flow with sample data, simulated permissions and in-memory state.
