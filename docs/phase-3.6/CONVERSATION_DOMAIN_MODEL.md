
# Conversation Domain Model

**Project:** PROJECT SENTRY\
**Phase:** 3.6.3 — Conversation Domain Model\
**Date:** 30 December 2026\
**Branch:** feature/firebase-integration\
**Status:** Implementation and technical validation completed; Git closure pending.

## 1. Purpose

This development phase introduces an immutable Dart domain
model representing persisted one-to-one Firebase conversations.

The implementation establishes a validated application-layer
representation of the Firestore messaging schema approved
during Phase 3.6.1 and enforced by the messaging security rules
implemented during Phase 3.6.2.

The model is intended for consumption by subsequent Firebase
conversation services, message services and state controllers.

## 2. Development baselines

Messaging security implementation baseline:

`745ffaf09abf3712e1838c3eb38bca6bc5fef6df`

Conversation model interim checkpoint covering Stages A and B:

`d69583a1278bdba65298a1ff3bd7c882b4318216`

The interim checkpoint was committed and synchronized with
GitHub before continuing the Firestore conversion implementation.

## 3. Architecture decision

The new Conversation class is implemented separately from
the existing ConversationModel class.

The existing ConversationModel belongs to the simulated
messaging architecture and remains unchanged.

This separation preserves compatibility with the existing
mock messaging controller, chat interface, scenario simulation
and recipient-focused security warning functionality.

Migration to real Firebase messaging will occur incrementally
during the subsequent service and UI integration phases.

## 4. Implementation deliverables

| File | Responsibility |
|---|---|
| lib/models/conversation.dart | Immutable Firebase conversation domain model |
| test/conversation_test.dart | Dedicated 44-test model validation suite |

No additional external package dependencies were introduced.

The model reuses the existing Cloud Firestore dependency and
SentryIdConstants identifier validation implementation.

## 5. Domain properties

| Property | Dart type | Responsibility |
|---|---|---|
| id | String | Canonical conversation document identifier |
| participantUids | List of String | Exactly two distinct Firebase UIDs |
| participantSentryIds | List of String | Positionally corresponding canonical SENTRY IDs |
| createdBy | String | Original conversation creator |
| createdAt | DateTime | Conversation creation timestamp |
| updatedAt | DateTime | Latest conversation activity timestamp |
| lastMessageId | Nullable String | Latest message document reference |

The conversation document identifier is not duplicated as
a Firestore document field.

All domain properties are final. Participant lists are
defensively copied and exposed as immutable collections.

## 6. Canonical conversation identity

A conversation identifier is constructed by sorting two
distinct canonical SENTRY identifiers in ascending ordinal
order and joining them with an underscore.

Each SENTRY identifier contains 18 characters. The resulting
conversation identifier contains 37 characters.

Example:

`SNT-ABCD-EFGH-JKLM_SNT-NPQR-STUV-WXYZ`

Firebase UIDs must remain positionally aligned with their
corresponding SENTRY identifiers during canonical ordering.

The canonicalPair utility sorts complete identity pairs.
Firebase UIDs must not be sorted independently.

Canonical conversation identifiers are identity metadata,
not authentication credentials or authorization tokens.

## 7. Runtime validation

The public factory constructor validates domain invariants
at runtime rather than relying on debug-only assertions.

Implemented validation includes:

- Exactly two participant UIDs and two SENTRY identifiers.
- Distinct participant UIDs and SENTRY identifiers.
- Valid participant UID length and path identifier constraints.
- Strict SENTRY identifier format validation.
- Canonical ascending SENTRY identifier order.
- Matching canonical conversation document identifier.
- Creator membership in the participant pair.
- UTC timestamp normalization.
- Supported Firestore timestamp date range.
- Activity timestamps not earlier than creation.
- Equal creation and activity timestamps for empty conversations.
- Valid nullable latest message identifier.

The client deliberately rejects whitespace-only UIDs.
This is more restrictive than the current messaging rules.

Local structural validation does not establish the actual
registered correspondence between a UID and SENTRY identifier.

## 8. Firestore conversion

The fromFirestore factory requires a separately supplied
conversation document identifier and exactly six stored fields.

Required fields:

- participantUids
- participantSentryIds
- createdBy
- createdAt
- updatedAt
- lastMessageId

Missing fields, unexpected fields and invalid runtime field
types are rejected using FormatException.

Firestore timestamps are converted to UTC DateTime values.

Timestamp values containing unsupported sub-microsecond
precision are rejected rather than silently truncated.

The supported timestamp date range is year 1 through year 9999.

The toFirestore method serializes an existing domain object
into the exact approved six-field document representation.

Serialized participant arrays are independent mutable copies
that cannot modify the original domain object.

The serialization method does not constitute a database
creation or update command.

New conversations must use server-authoritative creation
timestamps through the future Firebase conversation service.

Message creation and parent activity updates must use the
approved atomic persistence contract.

## 9. Membership utilities and equality

### 9.1 Membership utilities

containsParticipant performs an exact Firebase UID comparison.

otherParticipantUid returns the opposite participant's UID.

Recipient resolution for a nonparticipant throws ArgumentError.

These utilities provide local model functionality and do not
replace backend membership authorization.

### 9.2 Value equality

Conversation equality compares all seven domain properties.

Participant arrays are compared by ordered contents.
Timestamp equality represents the same instant.

Hash calculation includes the document identifier, participant
array contents, creator, timestamp values and latest message ID.

Equivalent independently constructed or deserialized records
compare equally and produce consistent hash codes.

Hash codes are intended for in-memory Dart collections.
They are not persistent identifiers or cryptographic fingerprints.

## 10. Implementation stages

| Stage | Scope | Result |
|---|---|---|
| A | Existing architecture and contract definition | Completed |
| B | Immutable construction and identity validation | Completed |
| C | Firestore serialization and deserialization | Completed |
| D | Membership utilities and value equality | Completed |
| E | Comprehensive boundary validation | Completed |
| F | Regression and engineering closure | Git closure pending |

## 11. Dedicated model test register

| Test range | Validation category | Passed |
|---|---|---:|
| CV-01–CV-08 | Core construction and identity | 8 |
| CV-09–CV-22 | Firestore conversion | 14 |
| CV-23–CV-32 | Membership and equality | 10 |
| CV-33–CV-44 | Boundary conditions | 12 |
| Total | Conversation domain model | 44 |

Boundary validation includes identifier length restrictions,
reserved identifiers, malformed SENTRY IDs, invalid participant
cardinalities, duplicate identities, digit-leading ordinal
ordering, exact creator membership, equal activity timestamps,
dynamically typed Firestore arrays and pre-epoch timestamp
precision.

All 44 Conversation domain model tests passed.

## 12. Defect and remediation register

During Stage C, Flutter static analysis identified three
duplicate import warnings across the model and test files.

The original diagnostic report was preserved.

Duplicate imports were removed without intentionally modifying
domain functionality or test objectives.

Post-correction validation established:

- 22 passing Conversation tests.
- Zero static analysis issues.
- Successful Dart formatting validation.

The subsequent membership, equality and boundary validation
stages completed without additional corrective implementation
changes.

## 13. Final application regression

The previously accepted Flutter regression baseline contained
682 passing unit and widget tests.

The introduction of 44 Conversation model tests increased
the complete Flutter regression suite to 726 tests.

Final regression results:

| Validation | Result |
|---|---|
| Conversation domain model tests | 44/44 |
| Full Flutter regression | 726/726 |
| Full Flutter regression exit code | 0 |
| Full Flutter regression duration | Approximately 38 seconds |
| Flutter static analysis | Zero issues |
| Dart formatting validation | Passed |
| Git whitespace validation | Passed |

The full regression includes existing application functionality
and the new Conversation domain model tests.

The Firestore security implementation was not modified during
this domain model development phase.

Device integration tests and Firestore rules tests were not
rerun as part of this model-only regression checkpoint.

## 14. Source integrity

Accepted local source SHA-256 fingerprints:

### Conversation domain model

`7E4D07F34F8F8174A8FC2CDC46F566B44D2402CF1BAA22DF36045E7C83AF6AC4`

### Conversation model tests

`135CF45BB30E7841B574A09927860FD4908EC18EC34FC5480DA1BBCC7E9675D1`

The model fingerprint remained unchanged during the expanded
Stage E boundary testing and final Flutter regression.

These fingerprints represent local file bytes. Git may normalize
line endings when storing files in the repository.

## 15. Evidence inventory

Testing evidence is maintained outside the application
repository under:

Testing Evidence / Phase 3.6 - Firebase Messaging Service /
03 Conversation Domain Model

The designated evidence inventory contains 13 validation logs,
including the original Stage C analysis warning report and
subsequent remediation evidence.

The evidence integrity manifest is:

`F-E04-Evidence-Integrity-Manifest.csv`

The manifest records filenames, byte lengths and SHA-256
fingerprints for the 13 validation artifacts.

Final Git synchronization and closure evidence will be
recorded separately after the implementation commit.

## 16. Cumulative project testing inventory

| Category | Passing inventory |
|---|---:|
| Flutter unit and widget tests | 726 |
| Device integration tests | 42 |
| Contact and identity security tests | 50 |
| Messaging security tests | 70 |
| Manual acceptance tests | 111 |
| Total automated inventory | 888 |
| Total passing inventory | 999 |

This inventory consolidates historical passing test results
across completed development phases.

It does not represent a single simultaneous test execution
or a measurement of exhaustive system coverage.

## 17. Limitations and outstanding work

The Conversation domain model provides structural validation
but does not independently establish:

- Firebase Authentication session validity.
- Registered UID-to-SENTRY-ID correspondence.
- Saved contact eligibility for new conversations.
- Actual server-authoritative timestamp origin.
- Server confirmation of cached or pending snapshots.
- Latest message reference existence.
- Atomic message persistence.
- Concurrent service reconciliation.
- Production Firebase deployment.
- Live two-device messaging functionality.

The model intentionally does not include message text,
unread counts, delivery receipts or risk assessment fields
in the persisted conversation document.

The tested behaviour does not constitute exhaustive security
assurance or production certification.

## 18. Engineering handover

The Conversation domain model establishes the application-layer
representation required for subsequent Firebase messaging
development.

The next development phase is:

Phase 3.6.4 — Message Domain Model

Subsequent phases will integrate conversation creation,
membership-constrained queries, live observation, message
persistence, pagination and session-isolated state management.

## 19. Related documentation

- [Firestore Messaging Schema](FIRESTORE_MESSAGING_SCHEMA.md)
- [Messaging Architecture](MESSAGING_ARCHITECTURE.md)
- [Messaging Architecture Decisions](MESSAGING_ARCHITECTURE_DECISIONS.md)
- [Messaging Security Invariants](MESSAGING_SECURITY_INVARIANTS.md)
- [Messaging Rules Completion Report](MESSAGING_RULES_COMPLETION_REPORT.md)

## 20. Acceptance conclusion

The Conversation domain model has passed its defined
implementation, functional validation, boundary testing
and Flutter regression requirements.

Formal Phase 3.6.3 closure remains conditional upon successful
documentation verification, Git commit, remote synchronization
and final engineering checkpoint verification.

No production deployment is authorized by this document.
