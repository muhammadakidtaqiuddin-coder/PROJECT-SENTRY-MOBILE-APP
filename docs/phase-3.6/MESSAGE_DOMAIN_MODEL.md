
# Message Domain Model

**Project:** PROJECT SENTRY\
**Phase:** 3.6.4 — Message Domain Model\
**Date:** 30 December 2026\
**Branch:** feature/firebase-integration\
**Status:** Implementation and technical validation completed; Git closure pending.

## 1. Purpose

This development phase introduces an immutable Dart domain model
representing persisted Firebase messages within one-to-one conversations.

The implementation follows the Firestore messaging schema approved
during Phase 3.6.1 and the messaging security rules implemented
during Phase 3.6.2.

Together with the Conversation domain model completed during
Phase 3.6.3, this model establishes the application-layer data
foundation for the upcoming Firebase messaging services.

## 2. Development baseline

Conversation domain model completion commit:

`3baca61fdd5039cabdea674d192f47373c03b87c`

Messaging security rules implementation commit:

`745ffaf09abf3712e1838c3eb38bca6bc5fef6df`

The development phase commenced from a clean and synchronized
feature/firebase-integration branch.

## 3. Architecture decision

The new Message class is implemented separately from the existing
MessageModel class.

The existing MessageModel belongs to the simulated messaging
architecture and includes local delivery status information.

The existing mock model, messaging controller, chat interface
and scenario simulation functionality remain unchanged.

Migration to Firebase-backed messaging will occur incrementally
during the subsequent service and presentation integration phases.

## 4. Implementation deliverables

| File | Responsibility |
|---|---|
| lib/models/message.dart | Immutable Firebase Message domain model |
| test/message_test.dart | Dedicated 44-test validation suite |

No additional external package dependencies were introduced.

The implementation reuses the Cloud Firestore dependency and
the identifier validators provided by the Conversation model.

## 5. Domain properties

| Property | Dart type | Responsibility |
|---|---|---|
| id | String | Message document identifier |
| conversationId | String | Canonical parent conversation identifier |
| senderUid | String | Firebase UID attributed to the sender |
| text | String | Original message text |
| type | String | Supported message type |
| createdAt | DateTime | Message creation timestamp |

All six domain properties are final.

Validated construction is performed through a public factory
constructor and a private immutable constructor.

Invalid structural input is rejected using FormatException.

## 6. Document identity

Messages are stored under the following Firestore path:

`conversations/{conversationId}/messages/{messageId}`

Message identifiers are scoped to their parent conversations.

The same message identifier may exist under two different
conversation document paths.

The application must therefore consider both the message ID
and parent conversation ID when identifying records globally.

The model reuses Conversation.isValidMessageId to validate
message document identifiers.

Supported message identifiers contain 1 through 128 characters
from the approved ASCII alphanumeric, underscore and hyphen
character set, excluding reserved document identifiers.

## 7. Canonical parent conversation identity

The parent conversation identifier consists of two distinct
canonical SENTRY identifiers joined by an underscore.

The resulting identifier contains 37 characters.

The constituent SENTRY identifiers must appear in ascending
ordinal order.

Message.isValidConversationId delegates canonical identity
construction to Conversation.canonicalId and compares the
result against the original supplied identifier.

Malformed, reversed and duplicate SENTRY identifier pairs
are rejected.

Local identifier validation does not establish that the
referenced conversation exists.

## 8. Sender attribution

The senderUid property represents the Firebase UID associated
with the message sender.

The model reuses Conversation.isValidParticipantUid to validate
the structural representation of the sender UID.

Sender identifiers are preserved without case conversion or
silent normalization.

Actual sender authorization, authentication and conversation
membership must be enforced by Firestore security rules
and the service layer.

## 9. Message text validation

Message text must satisfy the following client-side constraints:

- Nonempty content.
- Maximum length of 2,000 Dart UTF-16 code units.
- Nonblank content after whitespace inspection.

The original text is preserved without trimming, Unicode
normalization or case conversion.

Whitespace contributes to the total message length.

The trim method is used only to determine whether the
message consists exclusively of supported whitespace.

## 10. Unicode handling

The Dart String.length property measures UTF-16 code units,
rather than user-perceived characters or grapheme clusters.

The implemented policy permits:

- 2,000 ordinary ASCII letters.
- 2,000 tested Chinese BMP characters.
- 1,000 tested supplementary-plane smiley characters.

The model rejects text exceeding 2,000 UTF-16 code units.

Tests also establish preservation of composed and decomposed
Unicode sequences without silent normalization.

Previously completed Firestore emulator tests provide
supporting evidence for Unicode length handling.

Exact equivalence between Dart and Firestore Unicode and
whitespace validation has not been established exhaustively.

## 11. Supported message type

Only the message type `text` is supported within the FYP1 scope.

Unsupported types, including image, video, audio, file and
system messages, are rejected.

Message types are represented as strings matching the
approved Firestore schema.

Media messaging remains outside the current implementation
scope.

## 12. Timestamp validation

Message creation timestamps are normalized to UTC.

The supported Firestore timestamp date range is year 1
through year 9999.

The fromFirestore factory requires native Firestore Timestamp
values.

Unsupported sub-microsecond timestamp precision is rejected
rather than silently truncated.

Boundary validation covers the minimum and maximum supported
dates, pre-epoch values and microsecond-level preservation.

The Message model does not independently establish that a
timestamp originated from the Firebase server.

## 13. Firestore conversion

The fromFirestore factory requires the message document ID,
parent conversation ID and persisted document data.

Exactly four persisted fields are permitted:

- senderUid
- text
- type
- createdAt

Missing fields, unexpected fields and invalid runtime field
types are rejected.

The factory delegates structural validation to the existing
Message constructor.

The toFirestore method returns a new map containing exactly
the four approved persisted fields.

Document identity and parent conversation identity are not
duplicated inside the document fields.

Input and output maps cannot modify the original immutable
Message instance.

## 14. Persistence responsibility

The toFirestore method represents the persisted state of an
existing Message instance.

It is not a database creation command.

Future Firebase message creation services must use
server-authoritative timestamps through FieldValue.serverTimestamp.

Message creation and parent conversation activity updates
must follow the approved atomic persistence contract.

Message documents remain immutable under the existing
Firestore security rules.

Retry reconciliation and stable message identifier generation
remain service-layer responsibilities.

## 15. Sender identification utility

The isOutgoing method compares the supplied Firebase UID
against the stored senderUid using exact string equality.

The method returns true when both values match.

It does not authenticate the supplied identity, establish
conversation membership or grant access to a message.

The method is intended for application-layer classification
and future chat presentation.

## 16. Structural value equality

Message equality includes all six domain properties:

- Message document identifier.
- Parent conversation identifier.
- Sender UID.
- Original message text.
- Message type.
- Creation timestamp.

Timestamp equality represents the same instant.

Hash calculation includes the same domain properties, using
microsecondsSinceEpoch for the timestamp.

Equivalent independently constructed or deserialized messages
compare equally and produce consistent hash codes.

Messages with identical document IDs but different parent
conversations remain distinct.

Hash codes are intended for in-memory Dart collections,
not persistent identifiers or cryptographic verification.

## 17. Implementation stages

| Stage | Scope | Result |
|---|---|---|
| A | Architecture inspection and contract definition | Completed |
| B | Immutable construction and structural validation | Completed |
| C | Firestore serialization and deserialization | Completed |
| D | Sender utilities and value equality | Completed |
| E | Comprehensive boundary validation | Completed |
| F | Regression and engineering closure | Git closure pending |

## 18. Dedicated test register

| Test range | Validation category | Passed |
|---|---|---:|
| MSG-01–MSG-12 | Core construction | 12 |
| MSG-13–MSG-24 | Firestore conversion | 12 |
| MSG-25–MSG-34 | Sender utilities and equality | 10 |
| MSG-35–MSG-44 | Comprehensive boundary validation | 10 |
| Total | Message domain model | 44 |

All 44 Message domain model tests passed.

The combined Conversation and Message model test inventory
contains 88 passing dedicated tests.

## 19. Boundary validation register

| Test ID | Validation objective | Result |
|---|---|---|
| MSG-35 | Multilingual BMP text boundaries | PASS |
| MSG-36 | Supplementary Unicode code units | PASS |
| MSG-37 | Mixed text and whitespace boundaries | PASS |
| MSG-38 | Unicode whitespace rejection | PASS |
| MSG-39 | Exact Unicode representation | PASS |
| MSG-40 | Digit-leading canonical identity | PASS |
| MSG-41 | Malformed SENTRY identifier rejection | PASS |
| MSG-42 | Message identifier restrictions | PASS |
| MSG-43 | Exact sender UID preservation | PASS |
| MSG-44 | Firestore map isolation | PASS |

The accepted Message implementation remained unchanged
throughout the expanded Stage E boundary testing.

## 20. Defect and remediation register

During Stage B, Flutter static analysis identified one
unnecessary string interpolation brace in the test file.

Diagnostic:

`unnecessary_brace_in_string_interps`

The redundant braces were removed without modifying
the resulting string or intended test behaviour.

The original static analysis diagnostic was preserved.

Post-correction validation established:

- 12 passing Message construction tests.
- Zero static analysis issues.
- Successful Dart formatting validation.

Stages C, D and E completed without additional reported
implementation defects requiring remediation.

## 21. Final application regression

The previous Flutter regression baseline contained 726
passing unit and widget tests.

The introduction of 44 dedicated Message tests increased
the full Flutter regression inventory to 770 tests.

| Validation | Result |
|---|---|
| Message domain model tests | 44/44 |
| Full Flutter regression | 770/770 |
| Regression exit code | 0 |
| Regression duration | Approximately 40 seconds |
| Flutter static analysis | Zero issues |
| Static analysis duration | 9.2 seconds |
| Dart files validated | 141 |
| Files requiring formatting | 0 |
| Formatting validation exit code | 0 |

No application regression was detected by the executed
Flutter test suite.

Device integration and Firestore security rules tests were
not rerun during this model-only regression checkpoint.

## 22. Source integrity

Accepted local source SHA-256 fingerprints:

### Message domain model

`628413DD82A41FE1412E9B9BA82D8C69E471B722ED0E7402A38214A72B787BE8`

### Message domain model tests

`0CA81D84079C455EAA755F5DD28640D7CCF5D1CD6B829CB182EF374583BFF1DC`

Both fingerprints remained unchanged following the final
Flutter regression.

These fingerprints represent local file bytes. Git may
normalize line endings when storing repository content.

## 23. Evidence preservation

Testing evidence is maintained outside the application
repository under:

Testing Evidence / Phase 3.6 - Firebase Messaging Service /
04 Message Domain Model

The designated validation inventory contains 14 artifacts
with a combined size of 304,978 bytes.

The original Stage B static analysis diagnostic and its
successful remediation evidence are preserved.

The evidence integrity manifest is:

`F-E04-Evidence-Integrity-Manifest.csv`

The manifest records filenames, byte lengths and SHA-256
fingerprints for the designated validation artifacts.

Final Git synchronization and engineering checkpoint
evidence will be recorded separately.

## 24. Cumulative project testing inventory

| Category | Passing inventory |
|---|---:|
| Flutter unit and widget tests | 770 |
| Device integration tests | 42 |
| Contact and identity security tests | 50 |
| Messaging security tests | 70 |
| Manual acceptance tests | 111 |
| Total automated inventory | 932 |
| Total passing inventory | 1043 |

This inventory consolidates historical passing results
across completed development phases.

It does not represent a single simultaneous test execution
or exhaustive system coverage.

## 25. Limitations and outstanding work

The Message domain model provides structural validation
but does not independently establish:

- Firebase Authentication session validity.
- Actual sender authorization.
- Parent conversation existence.
- Sender membership in the parent conversation.
- Server-authoritative timestamp origin.
- Confirmed server snapshot provenance.
- Atomic message persistence.
- Stable message ID generation and retry reconciliation.
- Live message observation and pagination.
- Network interruption recovery.
- Production Firebase deployment.
- Live two-device messaging functionality.

Exact Unicode and whitespace validation parity with
Firestore remains a subsequent validation consideration.

The implemented model does not store delivery status,
read receipts, risk scores or duplicated recipient identifiers
inside persisted message documents.

The Message model is not an end-to-end encryption mechanism.

The completed model validation does not constitute
production security certification.

## 26. Engineering handover

The Conversation and Message domain models now provide
the application-layer representation required for Firebase
messaging service development.

The next development phase is:

Phase 3.6.5 — Firebase Conversation Service

Subsequent development will introduce authenticated
conversation initialization, canonical identity resolution,
membership-constrained queries, confirmed snapshot handling,
pagination and session-isolated observation.

Message persistence will be implemented separately during
Phase 3.6.6.

## 27. Related documentation

- [Firestore Messaging Schema](FIRESTORE_MESSAGING_SCHEMA.md)
- [Messaging Architecture](MESSAGING_ARCHITECTURE.md)
- [Messaging Architecture Decisions](MESSAGING_ARCHITECTURE_DECISIONS.md)
- [Messaging Security Invariants](MESSAGING_SECURITY_INVARIANTS.md)
- [Messaging Rules Completion Report](MESSAGING_RULES_COMPLETION_REPORT.md)
- [Conversation Domain Model](CONVERSATION_DOMAIN_MODEL.md)

## 28. Acceptance conclusion

The Message domain model has passed its defined construction,
Firestore conversion, sender identification, value equality,
boundary testing and Flutter regression requirements.

Formal Phase 3.6.4 closure remains conditional upon successful
documentation verification, Git commit, remote synchronization
and final engineering checkpoint verification.

No production deployment is authorized by this document.
