# Messaging Rules Feasibility Assessment

**Project:** PROJECT SENTRY\
**Phase:** 3.6.2-A–B\
**Date:** 29 December 2026\
**Branch:** feature/firebase-integration\
**Architecture baseline:** 086d65086543e3b0ce5dfd527f6646cf31adb576\
**Status:** Initial implementation and regression validation completed

## 1. Purpose

This document records the technical feasibility assessment, implementation decisions and unresolved constraints associated with the Firestore messaging authorization subsystem.

The implementation extends the existing Phase 3.5 authorization architecture without intentionally changing profile, directory or contact authorization policies.

## 2. Implementation summary

The messaging rules extension introduces:

- Conversation document schema validation.
- Registered participant identity validation.
- Contact-based conversation initiation.
- Canonical conversation identifiers.
- Participant-restricted conversation and message access.
- Authenticated sender attribution.
- Message schema and content validation.
- Server-authoritative timestamps.
- Immutable conversation membership and message history.
- Atomic message creation and conversation activity validation.

The original Firestore rules were extended by 217 lines, with zero original lines removed.

## 3. Implementation decisions

| ID | Decision |
|---|---|
| RID-01 | Preserve existing Phase 3.5 authorization policies. |
| RID-02 | Retain Firebase UID as the authorization authority. |
| RID-03 | Use ascending ordinal SENTRY ID ordering for canonical conversation identifiers. |
| RID-04 | Require a valid existing contact relationship for conversation initiation. |
| RID-05 | Preserve existing conversation membership following contact removal. |
| RID-06 | Limit conversation queries to a maximum of 30 documents. |
| RID-07 | Limit message queries to a maximum of 50 documents. |
| RID-08 | Restrict message identifiers to the candidate implementation's permitted format. |
| RID-09 | Apply a maximum message length of 2,000 using Firestore string-size validation. |
| RID-10 | Reject empty and whitespace-only messages. |
| RID-11 | Require atomic message creation and parent activity updates. |
| RID-12 | Execute database-clearing security test suites sequentially. |
| RID-13 | Restrict validation to synthetic local emulator data. |

These decisions describe the implementation candidate and must not be interpreted as evidence that every possible boundary condition has been tested.

## 4. Feasibility gate register

| Gate | Requirement | Current assessment |
|---|---|---|
| FG-01 | Canonical conversation identity | Initial ordinal-ordering and initiation cases passed; comprehensive uniqueness validation pending. |
| FG-02 | Atomic message consistency | Valid transmission and standalone-write rejection demonstrated; expanded consistency and concurrency validation pending. |
| FG-03 | Rules evaluation limits | Tested operations executed successfully; maximum access-call budget not independently quantified. |
| FG-04 | Membership query compatibility | Initial membership-filtered queries passed; additional restriction and pagination validation pending. |
| FG-05 | Safe conversation initialization | Missing and existing conversation lifecycle requires further service-level validation. |
| FG-06 | Unicode validation consistency | ASCII boundaries and representative multilingual content passed; full Dart parity pending. |
| FG-07 | Sequential test isolation | Initial consolidated execution passed with test concurrency set to one. |
| FG-08 | Existing security regression | All 50 existing tests passed following implementation. |

## 5. Firestore index configuration

The conversation collection has a proposed composite index containing:

- participantUids: ARRAY_CONTAINS
- updatedAt: DESCENDING

The index configuration is referenced by firebase.json.

Local emulator execution does not establish deployed composite index availability. Production index verification remains outside this validation stage.

## 6. Rule evaluation diagnostics

MS-T04 and MS-T27 produced null-value evaluation diagnostics while correctly rejecting unauthorized or incomplete operations.

These diagnostics did not cause test failures. Explicit missing-document handling should be reviewed during subsequent defensive validation.

## 7. Remaining architectural constraints

The following requirements remain outstanding:

- Expanded canonical identity uniqueness validation.
- Concurrent conversation initialization.
- Concurrent message transmission.
- Comprehensive conversation membership immutability validation.
- Additional query restriction and pagination validation.
- Unicode and whitespace parity between Dart and Firestore.
- Client session isolation and pending-operation lifecycle.
- Safe reconciliation of uncertain message commit outcomes.
- Production index verification.
- Blocking, reporting and abuse prevention.

The existing prototype does not establish end-to-end encryption or comprehensive protection against compromised authenticated accounts.

## 8. Conclusion

The initial messaging authorization implementation is feasible for the controlled PROJECT SENTRY prototype.

All 79 consolidated security tests passed on 29 December 2026. This establishes initial emulator compatibility and regression preservation, but does not constitute exhaustive security validation or production deployment approval.

Phase 3.6.2-C will address the remaining validation requirements.

## Related documentation

- [Messaging architecture](MESSAGING_ARCHITECTURE.md)
- [Firestore messaging schema](FIRESTORE_MESSAGING_SCHEMA.md)
- [Messaging security invariants](MESSAGING_SECURITY_INVARIANTS.md)
- [Architecture decisions](MESSAGING_ARCHITECTURE_DECISIONS.md)
- [Messaging rules validation](MESSAGING_RULES_VALIDATION.md)

## Subsequent Engineering Validation — 29 December 2026

The original findings in this document are retained as historical engineering records.

Subsequent Phase 3.6.2 validation expanded the messaging security suite to 70 tests and the consolidated Firestore security suite to 120 tests.

The final D3 and D4 checkpoints established:

- 120 passing Firestore security tests.
- Zero reported null-value evaluation diagnostics.
- 682 passing Flutter unit and widget tests.
- Zero Flutter static analysis issues.
- 137 Dart files checked with no formatting changes.
- Successful verification of all 18 Stage B and Stage C evidence files.

For the consolidated implementation status, final validation results, outstanding limitations and engineering handover, refer to the [Messaging Rules Completion Report](MESSAGING_RULES_COMPLETION_REPORT.md).

Production deployment and subsequent application-layer messaging implementation remain separate engineering activities.