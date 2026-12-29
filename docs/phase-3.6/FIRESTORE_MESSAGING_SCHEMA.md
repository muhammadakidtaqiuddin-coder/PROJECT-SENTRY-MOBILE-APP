# Firestore messaging schema

**PROJECT SENTRY | FYP1 | Phase 3.6.1 | 29 December 2026 (MYT)**

**Source baseline:** `7d8b2687a07405e7b691dd4577b2fab11434e0d1` (`feature/firebase-integration`); executable baseline `4052b64`. **Status:** architecture approved by project developer; implementation and emulator validation pending.

## Logical hierarchy
```text
users/{uid}                                      existing
users/{uid}/contacts/{contactUid}                existing
userDirectory/{sentryId}                         existing
conversations/{conversationId}                   proposed
conversations/{conversationId}/messages/{messageId} proposed
```
Existing profiles contain displayName, createdAt, updatedAt and sentryId (legacy profiles omit sentryId). Directory contains uid, displayName, createdAt. Contacts contain sentryId and addedAt; target UID is the document key. No migration to these collections is proposed. Firestore does not provide automatic foreign-key enforcement.

## Conversation document
All six fields are required, with no additional fields proposed.

| Field | Type | Creation | Mutability |
|---|---|---|---|
| participantUids | array<string> | Exactly two distinct valid UIDs | Immutable |
| participantSentryIds | array<string> | Two distinct canonical IDs; positionally mapped to UIDs | Immutable |
| createdBy | string | Authenticated initiator and member | Immutable |
| createdAt | timestamp | Server request time | Immutable |
| updatedAt | timestamp | Equal to createdAt initially | Only via atomic message send |
| lastMessageId | string or null | null initially | Only via atomic message send |

The creator must have a valid personal contact to the other registered participant. Both profile/directory pairs must be consistent at creation. No creator-specific administrative rights. No document deletion in prototype. Existing membership is independent of subsequent contact removal. An empty conversation is allowed; first send is a separate operation.

## Canonical identity
Proposed key: sort the two canonical SENTRY IDs in ascending ordinal order, join with `_`. Each ID is 18 characters; the result is 37 characters, and underscore cannot occur inside a valid SENTRY ID. Align the UID array with the sorted IDs. Example: `SNT-ABCD-EFGH-JKLM_SNT-NPQR-STUV-WXYZ`. Identity format is `SNT-XXXX-XXXX-XXXX` using `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` (32 symbols). The pair key is public-style identity metadata, not a secret or authorization token. Do not grant access just because a caller knows it.

The server must enforce pair uniqueness regardless of initiator, not rely on client sorting. The exact rules-compatible ordering predicate and concurrency behavior must be validated in 3.6.2; if unsupported, revise the design and record the ADR amendment before implementing the service. Do not grant broad reads of nonexistent conversation documents merely to simplify get-or-create; explicitly validate safe handling of missing versus unauthorized records. Existing conversation access must not require the original contact relationship.

Illustrative document (timestamp placeholders denote native Firestore Timestamp, not strings):
```json
{
  "participantUids": ["exampleUidAlpha", "exampleUidBeta"],
  "participantSentryIds": ["SNT-ABCD-EFGH-JKLM", "SNT-NPQR-STUV-WXYZ"],
  "createdBy": "exampleUidAlpha",
  "createdAt": "<server timestamp>",
  "updatedAt": "<server timestamp>",
  "lastMessageId": null
}
```

## Message document
Path: `conversations/{conversationId}/messages/{messageId}`. All four fields required; no extras. Path IDs not repeated as fields.

| Field | Type | Constraint |
|---|---|---|
| senderUid | string | Authenticated UID, existing parent member |
| text | string | Nonempty, maximum 2,000 characters |
| type | string | Exactly `text` |
| createdAt | timestamp | Server request time |

```json
{
  "senderUid": "exampleUidAlpha",
  "text": "Hello, are you available?",
  "type": "text",
  "createdAt": "<server timestamp>"
}
```

Message IDs are stable per logical send; generated once, retained for reconciliation, not derived from message content. Exact ID format and Unicode/whitespace validation semantics must be aligned between rules and Dart during 3.6.2–3.6.4. Client should reject blank drafts; do not claim equivalent server behavior until tested. Messages are create-only, not editable or deletable. No read receipts or delivery state stored. Local sending/failure state is not authoritative database content.

## Atomic activity contract
A successful send creates exactly one new message and advances the existing conversation's lastMessageId and updatedAt in the same atomic operation. Both timestamps must correspond to the server request time. Parent changes are restricted to activity fields. A message-only write, parent-only update, reference to a missing/pre-existing message, or mismatched metadata must be denied. Enforce bidirectional post-write consistency and pre-write novelty, with tests for multiple messages in one attempted operation, equal timestamps, concurrent participants, and retries. Exact rule expression and rule access-call budget remain unverified. No latest-text duplication. Concurrent sends must not lose messages or leave inconsistent metadata; deterministic list ordering resolves equal timestamps but is not a causal ordering guarantee.

## Queries and indexes
| Query | Filter | Order | Page |
|---|---|---|---|
| Conversation list | participantUids array-contains current UID | updatedAt DESC, document ID DESC (proposed tie direction) | 30 |
| Selected history | Exact parent messages subcollection | createdAt DESC, document ID DESC | 50 |
| Live window | Same selected parent | Same message ordering | Latest 50 |

Cursor: last document snapshot from a confirmed page. Merge by ID, preserve historical records when live window changes, reset on session change. Do not use unconstrained collection queries; rules do not filter results. Proposed composite index: conversations collection, participantUids ARRAY_CONTAINS, updatedAt DESC, matching document-key ordering; validate actual Firestore requirements and configure version-controlled index file in 3.6.2. Message single-field index sufficiency and deployed index behavior are not established by emulator alone. Explicit query limits in rules are a proposed hardening decision to evaluate, not a completed policy.

## Cardinality and privacy
User ↔ directory: one-to-one registered identity. User → contacts: one-to-many directional. User ↔ conversations: many-to-many logically, exactly two members per conversation. Conversation → messages: one-to-many. Message → sender: one registered member. No message text in directory, profile, contact, analytics or future ML telemetry. No additional identity copies beyond participant IDs. No retention/delete workflow in prototype; do not use real sensitive content for testing.

Related: [architecture](MESSAGING_ARCHITECTURE.md), [security invariants](MESSAGING_SECURITY_INVARIANTS.md), [ADRs](MESSAGING_ARCHITECTURE_DECISIONS.md).
