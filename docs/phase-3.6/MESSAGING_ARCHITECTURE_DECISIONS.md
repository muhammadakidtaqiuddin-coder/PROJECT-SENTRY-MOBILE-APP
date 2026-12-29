# Architecture decision record (ADR)

**PROJECT SENTRY | FYP1 | Phase 3.6.1 | 29 December 2026 (MYT)**

**Source baseline:** `7d8b2687a07405e7b691dd4577b2fab11434e0d1` (`feature/firebase-integration`); executable baseline `4052b64`. **Status:** architecture approved by project developer; implementation and emulator validation pending.

## Approval and status
The project developer approved the fourteen architecture acceptance criteria on 29 December 2026. These fifteen decisions capture that approval. Approval is for design, not evidence of implementation. ADR-03 and ADR-11 retain mandatory feasibility gates; exact rule mechanics and operational details remain pending.

| ID | Approved decision | Rationale / trade-off |
|---|---|---|
| ADR-01 | One-to-one text messaging | Limits FYP1 complexity; group and media support deferred |
| ADR-02 | Firebase UID as identity authority | Stable authenticated ownership; SENTRY ID only discovery |
| ADR-03 | Canonical participant-pair identity | Single conversation per pair; sorted SENTRY ID key proposed, backend enforceability pending |
| ADR-04 | Existing personal contact required for new initiation | Reuses contact subsystem; does not establish recipient consent |
| ADR-05 | Reciprocal contact not required | Supports directional relationships; recipient can reply as member |
| ADR-06 | Preserve conversation after contact removal | Protects history; removal is not blocking |
| ADR-07 | Message subcollection per conversation | Bounded independent query and validation; no growing message array |
| ADR-08 | Text-only, maximum 2,000 characters | Bounded prototype payload; exact Unicode/blank handling to validate |
| ADR-09 | Immutable messages | Simplifies attribution/integrity; editing and deletion deferred |
| ADR-10 | Firestore server timestamps | Avoids trusting client clock; ties need deterministic order |
| ADR-11 | Atomic message creation and activity update | Avoids inconsistent metadata; rules feasibility and concurrency pending |
| ADR-12 | Last-message reference, not duplicated text | Reduces data duplication; preview reads may cost extra |
| ADR-13 | Page sizes 30 conversations / 50 messages | Bounds initial queries; live-window merging and index validation required |
| ADR-14 | Existing session guards and lifecycle patterns | Preserves reliability; reconcile ambiguous commits and clear stale state |
| ADR-15 | Separate content-free behavioral pipeline | Aligns privacy-preserving FYP2 objective; no ML fields or telemetry implementation yet |

## Alternatives considered
- Random conversation IDs alone: simple but cannot guarantee one pair/one conversation; deterministic pair chosen subject to backend validation.
- Reciprocal contact requirement: more restrictive but inconsistent with accepted one-way initiation policy; blocking/consent must be addressed separately before broader use.
- Embedded message arrays: rejected due to growth and pagination limitations.
- Duplicated last-message text: deferred to avoid consistency and privacy duplication; measure preview lookup overhead in 3.7.
- Client timestamps and blind send retries: rejected in favor of authoritative timestamps and stable operation reconciliation.
- Full offline synchronization and E2EE: outside initial scope; do not imply privacy guarantees not implemented.

## Design review acceptance record
Approved: one-to-one scope; conversation schema; message schema; canonical pair identity requirement; contact initiation; preservation after contact removal; participant authorization; MI-01–18; atomic transmission; pagination/observation; session isolation; FYP2 separation; source organization; implementation sequence. The approval does not waive outstanding technical feasibility or testing gates.

## Outstanding decisions and exit criteria
3.6.2 must validate rules-compatible canonical ordering and pair uniqueness, atomic two-document integrity, query authorization and rule access-call limits. Determine safe nonexistent-document semantics, stable message ID format, string validation parity, index requirements and explicit query limit enforcement. The proposed descending document-ID tie direction is a documentation refinement of the approved deterministic tie requirement; confirm during implementation. No schema changes to existing collections are authorized by this record. Amend ADRs explicitly if feasibility requires changing the approved design. No live deployment or source code changes during this documentation step.

## Traceability and installation
The reviewed branch is `feature/firebase-integration`, baseline `7d8b2687a07405e7b691dd4577b2fab11434e0d1`. Prior Phase 3.5 implementation `4052b64` remains the executable baseline. See committed `docs/phase-3.5/CONTACT_IDENTITY_ARCHITECTURE.md` and `docs/phase-3.5/PHASE_3.5_HANDOVER.md`; their C7-pending status is historical. Extract the four files under `docs/phase-3.6/` into the repository after checking for existing files. Review and stage only intended documentation. Keep evidence, APKs and emulator backups outside version control. No Git write performed by this package.

Related: [architecture](MESSAGING_ARCHITECTURE.md), [schema](FIRESTORE_MESSAGING_SCHEMA.md), [invariants](MESSAGING_SECURITY_INVARIANTS.md).
