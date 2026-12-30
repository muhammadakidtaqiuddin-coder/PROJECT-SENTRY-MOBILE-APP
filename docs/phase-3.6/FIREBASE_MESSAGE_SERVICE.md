
# Firebase Message Service

## 1. Document Information

- Project: PROJECT SENTRY
- Development phase: Phase 3.6.6
- Development date: 30 December 2026
- Component: Firebase Message Service
- Platform: Android
- Framework: Flutter and Dart
- Persistence: Firebase Cloud Firestore
- Authentication: Firebase Authentication

## 2. Purpose

The Firebase Message Service implements persistent,
authenticated, one-to-one text messaging using the
conversation lifecycle foundation established in
Phase 3.6.5.

The service provides message sending, retrieval,
history pagination, real-time observation and
authentication session isolation.

Integration with the messaging controllers and
application interface remains outstanding.

## 3. Implementation Architecture

### MessageService

Defines the public service interface and immutable
message pagination contract.

Supported operations:

- sendTextMessage
- getMessage
- listMessages
- watchMessages

All operations return typed MessagingResult values.

### MessageSender

Coordinates authenticated message persistence.

Responsibilities:

- Validate conversation and message identifiers.
- Validate submitted message text.
- Confirm participant membership.
- Derive sender identity from authentication.
- Reconcile existing stable message identifiers.
- Submit atomic Firestore write batches.
- Confirm acknowledged writes through server reads.
- Suppress results from invalidated sessions.

### MessageReader

Coordinates confirmed message retrieval.

Responsibilities:

- Validate authenticated conversation membership.
- Retrieve individual messages.
- Retrieve bounded message history pages.
- Validate message sender attribution.
- Enforce deterministic message ordering.
- Issue conversation-scoped pagination cursors.
- Observe confirmed real-time message snapshots.
- Manage observation cancellation and disposal.

### FirebaseMessageService

Composes MessageSender and MessageReader under
a shared authentication lifecycle.

Additional responsibilities:

- Authentication generation tracking.
- Concurrent local duplicate-send prevention.
- Authentication observation failure handling.
- Coordinated service and subscription disposal.

The persistence gateways support dependency injection
for isolated unit testing.

## 4. Firestore Persistence Contract

Message collection:

    conversations/{conversationId}/messages/{messageId}

Message document fields:

| Field | Type |
|---|---|
| senderUid | String |
| text | String |
| type | String |
| createdAt | Timestamp |

The supported message type is text.

Message text must be nonblank and must not exceed
2000 Dart UTF-16 code units.

Submitted whitespace is preserved.

The authenticated sender UID is derived internally
rather than accepted from the calling application.

No additional Firestore schema fields are introduced.

## 5. Atomic Message Sending

Message persistence uses a Firestore write batch.

The batch performs two related operations:

1. Create the immutable message document.
2. Update the existing parent conversation activity.

Updated parent fields:

- lastMessageId
- updatedAt

Both message creation and parent activity timestamps
use FieldValue.serverTimestamp().

The existing Firestore security rules enforce the
relationship between the new child document and
the parent activity update.

Standalone message creation and standalone activity
updates remain prohibited.

Conversation initialization and first message creation
remain separate operations.

## 6. Stable Message Identifiers

The calling layer supplies a stable message identifier
for each logical send.

The same identifier must be retained during retries
and reconciliation.

When a message already exists, its identity, sender,
type and original text must match the logical send
before it can be returned as a successful result.

Conflicting message data produces a
message-id-conflict failure.

Previously committed messages are not overwritten.

Reconciliation of an older message does not change
the parent conversation activity pointer.

## 7. Concurrent Sending and Reconciliation

The concrete service maintains an in-memory set of
in-flight logical sends.

Each in-flight identifier is scoped by:

- Authentication generation.
- Conversation identifier.
- Message identifier.

Simultaneous duplicate requests within one service
instance return operation-in-progress.

Separate service instances rely on stable identifiers
and authoritative Firestore immutability rules.

Uncertain write outcomes are reconciled using
confirmed reads of the original message identifier.

The implementation does not automatically replay
uncertain write mutations.

Acknowledged writes with unsuccessful confirmation
return committed-refresh-required.

Unresolved write outcomes return
unknown-commit-outcome.

Exactly-once logical message execution across
application process termination is not established.

## 8. Message History Pagination

Message history uses:

- The selected conversation's messages subcollection.
- Descending createdAt ordering.
- Descending document identifier tie-breaking.
- A maximum page size of 50.
- Native Firestore snapshot continuation cursors.

Each continuation cursor is restricted to its issuing
reader, conversation and authentication generation.

A full page provides a continuation cursor.

A partial page does not provide a continuation cursor.

Returned pages reject:

- Duplicate message identifiers.
- Invalid ordering.
- Mixed-conversation records.
- Invalid sender membership.
- Unsupported page sizes.
- Invalid continuation combinations.
- Overlapping pagination boundaries.

Native integration testing validates 51 messages
across the 50-message pagination boundary.

## 9. Real-Time Observation

The service observes the newest bounded message page.

Firestore metadata changes are included in snapshot
observation.

Cached and pending-write snapshots are excluded from
confirmed message results.

Conversation membership is verified before starting
the observation subscription.

Observations terminate following authentication
invalidation, service disposal or terminal errors.

Combining the live window with older loaded history
is reserved for the messaging controller layer.

## 10. Authentication and Security

Firestore security rules remain the authoritative
authorization boundary.

The service provides additional validation of:

- Authentication state.
- Conversation membership.
- Message sender attribution.
- Document identity.
- Returned record integrity.
- Session generation.
- Pagination cursor ownership.

Removing an existing contact does not revoke
established conversation membership.

Both participants retain the ability to exchange
messages within an existing conversation.

Session invalidation prevents stale operation results
from being returned as current-session data.

Session invalidation cannot reverse backend writes
that have already committed.

## 11. Controlled Error Handling

The existing MessagingResult and MessagingErrorMapper
components are reused.

Additional message-specific error codes:

- message-not-found
- message-id-conflict
- invalid-message-cursor

Failures return controlled descriptions rather than
raw Firebase exception messages.

## 12. Testing and Validation

### Dedicated Message Service Unit Tests

| Component | Test cases |
|---|---:|
| Message service contracts | 14 |
| Message sender | 20 |
| Message retrieval and pagination | 16 |
| Real-time observation | 11 |
| Concrete service and reliability | 12 |
| Total | 73 |

Test identifiers: MSV-01 through MSV-73.

Result: 73 passed, zero failed.

### Android Firebase Integration

| Test ID | Validation objective |
|---|---|
| MVI-01 | Unauthenticated operation rejection |
| MVI-02 | Atomic message and parent persistence |
| MVI-03 | Bidirectional messaging after contact removal |
| MVI-04 | Stable-ID reconciliation |
| MVI-05 | Unrelated account isolation |
| MVI-06 | Concurrent send reconciliation |
| MVI-07 | Confirmed real-time observation |
| MVI-08 | Authentication lifecycle |
| MVI-09 | Native message history pagination |
| MVI-10 | Invalid input and unchanged persistence |

Result: 10 passed, zero failed.

The integration suite executes against Firebase
Authentication and Cloud Firestore emulators on
a physical Android device.

Synthetic accounts are used throughout testing.

### Regression Validation

| Validation suite | Passed |
|---|---:|
| Dedicated message service tests | 73 |
| Dedicated conversation service tests | 60 |
| Combined messaging unit regression | 133 |
| Android message integration | 10 |
| Android conversation integration | 8 |
| Firestore security regression | 120 |
| Complete Flutter regression | 903 |

Static analysis: zero issues.

## 13. Engineering Remediation

The original MessageSender constructor produced three
prefer_initializing_formals lint violations.

The constructor was corrected using initializing
formals without intentionally changing behaviour.

All affected tests subsequently passed.

Stage G validation was executed through an external
PowerShell script after difficulties executing the
original consolidated terminal command.

The revised script successfully completed the
messaging unit regression, Firestore security tests
and both Android integration suites.

No functional Dart remediation was required during
the recorded Stage G integration execution.

The Firestore security rules, indexes and shared
emulator fixture remained unchanged.

## 14. Historical Testing Inventory

| Category | Test cases |
|---|---:|
| Flutter unit and widget tests | 903 |
| Android integration tests | 60 |
| Firestore security tests | 120 |
| Historical automated inventory | 1083 |
| Historical manual acceptance tests | 111 |
| Total historical inventory | 1194 |

Repeated regression executions are not counted as
additional unique test cases.

These figures represent cumulative accepted testing
inventory rather than one simultaneous test run.

## 15. Testing Evidence

External evidence directory:

    Testing Evidence/
      Phase 3.6 - Firebase Messaging Service/
        06 Firebase Message Service/

Evidence includes:

- Architecture baseline inspection.
- Message service contract validation.
- Atomic sending validation.
- Static analysis and lint remediation.
- Retrieval and pagination validation.
- Real-time observation validation.
- Service reliability validation.
- Firebase emulator startup evidence.
- Firestore security regression.
- Android message integration.
- Android conversation regression.
- Complete Flutter regression.
- Final static analysis.
- SHA-256 evidence manifest.
- Final engineering checkpoint.

Unsuccessful validation records are preserved.

## 16. Known Limitations

- Simultaneous independent-device messaging has
  not yet been validated through this component.
- Bidirectional Android integration uses sequential
  account switching.
- Cross-instance concurrency uses a shared physical
  device and Firebase client environment.
- Offline write recovery is not exhaustively tested.
- Stable message identity persistence across process
  termination remains a controller responsibility.
- Production Firestore index compatibility remains
  subject to deployment validation.
- Firebase-backed messaging controllers and UI
  integration remain outstanding.
- End-to-end encryption is outside the current scope.
- No production Firebase deployment is performed.

## 17. Engineering Handover

Phase 3.6.6 provides the Firebase-backed message
persistence and observation foundation.

The next development phase is:

Phase 3.6.7 - Messaging Controllers and Scopes.

The controller layer will coordinate conversation
and message services, application state, logical
send identifiers, history pagination, live-window
merging and authentication lifecycle integration.
