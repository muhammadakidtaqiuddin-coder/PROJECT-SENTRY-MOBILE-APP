# Messaging Rules Expanded Validation

**Project:** PROJECT SENTRY\
**Phase:** 3.6.2-C\
**Date:** 29 December 2026\
**Branch:** feature/firebase-integration\
**Environment:** Disposable local Firebase Emulator Suite\
**Status:** Expanded functional validation passed; engineering closure pending

## 1. Purpose

This document records the expanded validation of the Firestore messaging authorization subsystem following the initial Phase 3.6.2-B implementation.

The validation addresses canonical conversation identity, participant isolation, conversation immutability, sender attribution, message integrity, atomic consistency, concurrent operations, bounded queries and text validation.

## 2. Consolidated execution register

| Stage | Messaging tests | Total security tests | Passed | Failed |
|---|---:|---:|---:|---:|
| B6 | 29 | 79 | 79 | 0 |
| C1 | 29 | 79 | 79 | 0 |
| C2 | 36 | 86 | 86 | 0 |
| C3 | 44 | 94 | 94 | 0 |
| C4 | 52 | 102 | 102 | 0 |
| C5 | 60 | 110 | 110 | 0 |
| C6 | 70 | 120 | 120 | 0 |

All recorded consolidated executions completed successfully with exit code zero.

Repeated executions are not counted as additional test cases.

## 3. Expanded messaging test register

| Test ID | Validation objective | Result |
|---|---|---|
| MS-T30 | Canonical conversation identifier consistency | PASS |
| MS-T31 | Canonical participant ordering | PASS |
| MS-T32 | Distinct registered participant identities | PASS |
| MS-T33 | Existing conversation state preservation | PASS |
| MS-T34 | Concurrent conversation initialization | PASS |
| MS-T35 | Empty membership query handling | PASS |
| MS-T36 | Shared conversation resolution | PASS |
| MS-T37 | Missing conversation direct-read restriction | PASS |
| MS-T38 | Canonical document identifier enforcement | PASS |
| MS-T39 | Invalid ordering and duplicate identity rejection | PASS |
| MS-T40 | Cross-conversation membership isolation | PASS |
| MS-T41 | Participant UID immutability | PASS |
| MS-T42 | Participant SENTRY ID immutability | PASS |
| MS-T43 | Conversation creator immutability | PASS |
| MS-T44 | Conversation creation timestamp immutability | PASS |
| MS-T45 | Unauthenticated message submission restriction | PASS |
| MS-T46 | Authenticated sender attribution | PASS |
| MS-T47 | Required message field validation | PASS |
| MS-T48 | Exact message schema enforcement | PASS |
| MS-T49 | Supported message type enforcement | PASS |
| MS-T50 | Message text data type validation | PASS |
| MS-T51 | Server-authoritative message timestamp | PASS |
| MS-T52 | Bidirectional message schema and attribution | PASS |
| MS-T53 | Sequential message activity consistency | PASS |
| MS-T54 | Repeated logical message submission preservation | PASS |
| MS-T55 | Multi-message atomic operation rejection | PASS |
| MS-T56 | Separate conversation initialization lifecycle | PASS |
| MS-T57 | Existing parent conversation requirement | PASS |
| MS-T58 | Concurrent bidirectional message transmission | PASS |
| MS-T59 | Concurrent duplicate submission handling | PASS |
| MS-T60 | Independent conversation activity consistency | PASS |
| MS-T61 | Membership-constrained conversation queries | PASS |
| MS-T62 | Conversation query limit enforcement | PASS |
| MS-T63 | Membership query identity consistency | PASS |
| MS-T64 | Message query limit enforcement | PASS |
| MS-T65 | Conversation cursor pagination | PASS |
| MS-T66 | Message cursor pagination | PASS |
| MS-T67 | Multibyte BMP text boundaries | PASS |
| MS-T68 | Supplementary Unicode characterization | PASS |
| MS-T69 | Nonblank whitespace preservation | PASS |
| MS-T70 | Authorized parent requirement for message retrieval | PASS |

## 4. Missing-document handling corrections

Five messaging helper functions were revised during C1:

- messagingIdentityMatches
- messagingHasSavedContact
- activityReferencesNewMessage
- messageHasMatchingActivity
- canReadConversationMessages

Explicit null checks were introduced before accessing referenced document data.

The corrections eliminated the two previously observed null-value evaluation diagnostics while preserving the expected authorization rejection outcomes.

The final C6 consolidated regression reported zero null-value diagnostics.

Relative to the original Phase 3.5 rules baseline, the current rules revision contains 238 added lines and zero removed lines.

## 5. Security invariant traceability

| Invariant | Principal evidence | Assessment |
|---|---|---|
| MI-01 | MS-T05, MS-T12, MS-T18, MS-T45 | Tested authentication restrictions passed |
| MI-02 | MS-T01, MS-T07, MS-T32, MS-T39 | Tested participant cardinality and uniqueness passed |
| MI-03 | MS-T01–03 | Positive registered identity cases passed |
| MI-04 | MS-T06, MS-T08 | Tested creator restrictions passed |
| MI-05 | MS-T01, MS-T02, MS-T04, MS-T28 | Tested contact lifecycle requirements passed |
| MI-06 | MS-T30–36, MS-T38–39 | Expanded canonical identity validation passed |
| MI-07 | MS-T41–44 | Tested conversation immutability passed |
| MI-08 | MS-T11–12, MS-T18, MS-T37, MS-T40, MS-T70 | Tested participant isolation passed |
| MI-09 | MS-T13–14, MS-T61–66 | Tested membership queries and pagination passed |
| MI-10 | MS-T16–19, MS-T45, MS-T57 | Tested submission authorization passed |
| MI-11 | MS-T46, MS-T52 | Tested sender attribution passed |
| MI-12 | MS-T20–24, MS-T47–50, MS-T67–69 | Expanded message validation passed |
| MI-13 | MS-T10, MS-T16, MS-T51–52 | Tested timestamp requirements passed |
| MI-14 | MS-T25, MS-T54 | Tested message immutability passed |
| MI-15 | MS-T16–17, MS-T26–27, MS-T53–60 | Expanded atomic consistency validation passed |
| MI-16 | MS-T15 | Conversation deletion restriction passed |
| MI-17 | CS-T01–50, MS-T29 | Existing authorization regression preserved |
| MI-18 | Future service and controller validation | Pending |

These assessments apply only to the executed scenarios and do not constitute exhaustive security assurance.

## 6. Unicode characterization

The Firestore emulator produced the following results:

| Text fixture | UTF-16 code units | Outcome |
|---|---:|---|
| 2,000 ASCII characters | 2,000 | Accepted |
| 2,001 ASCII characters | 2,001 | Rejected |
| 2,000 Chinese BMP characters | 2,000 | Accepted |
| 2,001 Chinese BMP characters | 2,001 | Rejected |
| 1,000 supplementary Unicode symbols | 2,000 | Accepted |
| 2,000 supplementary Unicode symbols | 4,000 | Rejected |
| 2,001 supplementary Unicode symbols | 4,002 | Rejected |

The results are consistent with UTF-16 code-unit counting.

The recommended Message domain model validation candidate uses Dart String.length with a maximum of 2,000 code units.

Nonblank message text retains its submitted leading and trailing whitespace. Trimming is used for nonblank validation rather than automatic content modification.

Exact supplementary-character boundary behaviour at 1,001 symbols and comprehensive whitespace parity remain unverified.

## 7. Query constraints

The following query restrictions were demonstrated:

- Conversation queries require authenticated membership constraints.
- Conversation queries enforce a maximum page size of 30.
- Message history queries enforce a maximum page size of 50.
- Unbounded queries are rejected in the tested scenarios.
- Stable-dataset cursor pagination preserves ordering and avoids duplicate results.
- Message retrieval requires an existing authorized parent conversation.

The tests do not establish pagination correctness under continuously changing live datasets or production composite index availability.

## 8. Evidence register

Evidence directory:

`Testing Evidence/Phase 3.6 - Firebase Messaging Service/02 Messaging Security Rules`

| Evidence ID | Filename |
|---|---|
| C1-E01 | C1-E01-Missing-Document-Regression.txt |
| C2-E01 | C2-E01-Canonical-Identity-Validation.txt |
| C2-E02 | C2-E02-Consolidated-Regression.txt |
| C3-E01 | C3-E01-Participant-Isolation-Validation.txt |
| C3-E02 | C3-E02-Consolidated-Regression.txt |
| C4-E01 | C4-E01-Message-Integrity-Validation.txt |
| C4-E02 | C4-E02-Consolidated-Regression.txt |
| C5-E01 | C5-E01-Atomic-Consistency-Validation.txt |
| C5-E02 | C5-E02-Consolidated-Regression.txt |
| C6-E01 | C6-E01-Query-and-Text-Validation.txt |
| C6-E02 | C6-E02-Consolidated-Regression.txt |

Terminal execution results were reviewed. A separate evidence integrity manifest is required during C7 consolidation.

## 9. Source integrity checkpoint

Current firestore.rules SHA-256:

`575A444BFCCF3A5D3BE6DBCCD363AA463D3D0C8BC72903D211F5A9559D36F969`

Current messaging.rules.test.mjs SHA-256:

`4C8848B4D9696EA5FF96DEB97B4FFDBD5816512500411AD2C55448C0B8A683AE`

The rules checksum remained unchanged throughout C2–C6.

## 10. Final C6 regression result

- Security tests: 120
- Passed: 120
- Failed: 0
- Cancelled: 0
- Skipped: 0
- Todo: 0
- Duration: 9829.6799 ms
- Exit code: 0
- Null-value diagnostics: 0

## 11. Cumulative project test inventory

| Category | Passing inventory |
|---|---:|
| Flutter unit and widget tests | 682 |
| Integration tests | 42 |
| Contact and identity security tests | 50 |
| Messaging security tests | 70 |
| Manual acceptance tests | 111 |
| **Total** | **955** |

Automated test inventory: 844.

Manual acceptance inventory: 111.

The inventory includes previously established passing results and does not represent a single complete application regression execution.

## 12. Remaining limitations

- Production Firebase deployment and composite index verification remain outstanding.
- Complete Dart and Firestore validation parity requires model-level testing.
- Concurrent emulator requests do not establish production scalability.
- Stable message identifiers prevent duplicate document creation in the tested scenarios but do not independently guarantee exactly-once delivery.
- Network interruption recovery and uncertain commit reconciliation require service-level validation.
- Client session isolation requires service, controller and integration testing.
- Registered identity failure combinations and message identifier boundary coverage are not exhaustive.
- Blocking, reporting and abuse prevention remain outside the current implementation.
- End-to-end encryption is not established by the authorization rules.

## 13. Acceptance conclusion

The expanded messaging authorization validation passed within its defined local emulator scope.

The implementation is suitable for progression to the next controlled prototype engineering stage, subject to Stage D final regression, documentation reconciliation and Git checkpoint establishment.

No production deployment is authorized by this assessment.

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