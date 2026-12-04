# Intelligence architecture

IntelligenceService accepts a CapturedItem and returns an Interpretation. The public output contains ProcessedContent and typed ActionProposal values. Interpretation validates result size, entity confidence, source references, proposal source ownership, initial action state and outgoing URL schemes. Inference has no repository, permission or execution authority.

## Implemented offline provider

DeterministicIntelligence uses processor version rules.meal-plan.v1. It recognizes a small explicit city vocabulary, English/Italian weekday phrases and explicit group sizes, then proposes meal or visit actions. A URL result contains the supplied link and a limitation statement. Unrecognized text remains available for manual review.

Extracted literal entities carry original excerpts and a confidence of 1 for the bounded pattern match. That score describes the literal detection. The inferred intention remains separate and unconfirmed. Multiple meanings, city aliases and date resolution require future evaluation and normalization work. Temporal phrases are preserved as text. No event date is inferred automatically.

DevelopmentFixtures provides English and Italian versions of the signature scenario. Fixtures are inserted only through a labelled user control or automated tests. They never imply an authorized integration or live personal data.

## Provider evolution

Future providers must decode and validate typed results before persistence. Add tests for malformed fields, provenance mismatches, hallucinated certainty and adversarial content before enabling a model. Model prompt versions, evaluation corpora, usage budgets, routing and cost controls belong to that increment.

Apple Foundation Models is an optional future provider candidate for compatible operating systems and hardware. Evaluate its current SDK availability, runtime availability and structured-generation behavior on an Apple machine. Preserve the deterministic provider for unsupported and offline devices. The initial application targets iOS 17 and has no Foundation Models dependency. [Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels)

Cloud inference requires user-visible transfer consent, an authenticated backend, provider-secret isolation, redacted observability, content retention controls and cancellation/retry policies. The client will call that backend through another IntelligenceService implementation. Supabase/PostgreSQL can be evaluated for later authorized synchronization and retrieval once required by the product scope.
