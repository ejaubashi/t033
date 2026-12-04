# Roadmap

## Current increment

Phase 0 and the text-and-URL Phase 1 implementation are present. Portable domain, inference, persistence and execution-coordination tests pass on Linux and macOS. The SwiftUI app and Share Extension compile in the remote unsigned simulator build. On-device acceptance remains pending.

The reviewed-plan milestone adds transactional propagation of corrected capture context, user-owned event fields, refreshed place-based suggestions and plan-oriented Space overviews. Each implementation milestone is developed in Swift and mirrored in the hosted browser preview for review. A GitHub macOS workflow now runs core tests and the unsigned simulator build remotely.

## Next milestone

Close runtime acceptance on macOS and a signed iPhone installation. Configure the common App Group and exercise external sharing, event creation, permission denial, app restart and interruption recovery. Complete VoiceOver, accessibility-size, light/dark and iPad layout review. Record launch/capture baselines on supported devices and fix observed issues before widening scope.

## Phase 2 · Intelligence foundation

Expand evaluation data beyond the two development fixtures. Add provider conformance tests for typed outputs and provenance. Evaluate optional on-device models and Vision OCR on supported devices while preserving deterministic fallback. Introduce cloud inference only with an authenticated backend and explicit transfer controls.

## Phase 3 · Context

Implement entity normalization, deduplication, explicit relationship queries and useful cross-capture suggestions. Extend spaces with decisions and tasks when a concrete workflow requires them. Use relational queries until measured retrieval needs justify additional infrastructure.

## Phase 4 · Actions

Add a user-visible reconciliation workflow for uncertain events. Introduce further documented integration adapters, permission revocation behavior, durable attempt history and supported reminders. Keep external effects inside the approval and receipt lifecycle.

## Phase 5 · Anticipation

Detect opportunities from authorized data under iOS execution limits. Add preferences and feedback controls, and evaluate suggestions with real tasks. Passive surveillance is excluded from the product boundaries.

## Phase 6 · Production readiness

Complete security/privacy assessments, accessibility audit, device performance profiling, reliability testing, App Store metadata and privacy review, and TestFlight distribution. Plan production infrastructure only for capabilities that require it.
