# Messaging architecture

**PROJECT SENTRY | FYP1 | Phase 3.6.1 | 29 December 2026 (MYT)**

**Source baseline:** `7d8b2687a07405e7b691dd4577b2fab11434e0d1` (`feature/firebase-integration`); executable baseline `4052b64`. **Status:** architecture approved by project developer; implementation and emulator validation pending.

## Purpose and scope
Implement private one-to-one text messaging as a new layer over Firebase Authentication, registered SENTRY identities and personal contacts. Preserve existing services and Android environment separation. FYP1 includes conversation creation, list and history, text transmission, realtime confirmed observations, pagination, sender attribution, duplicate-send protection and account isolation. Deferred: groups, attachments, calls, editing/deletion, typing, read receipts, notifications, blocking, E2EE and ML inference.

## Reviewed baseline
The feature branch HEAD was independently retrieved in the preceding design review. Relevant committed files included `lib/main.dart`, `lib/providers/contact_controller.dart`, `lib/models/contact.dart`, `lib/navigation/app_routes.dart`, `firestore.rules` and the Phase 3.5 architecture/handover documents. The prior implementation review also covered the profile/contact services, identity constants and reliability utilities. The source is not an exhaustive repository audit. Existing default-deny rules do not authorize messaging. The accepted baseline has 682 Flutter, 42 Firebase integration and 50 rules tests (774 automated); 111 historical/manual passes including 16 physical Android acceptance tests, cumulative inventory 885, not necessarily unique scenarios. No new tests have been executed for Phase 3.6.

## Layers and ownership
```text
Flutter presentation (Phase 3.7)
  Conversation list / chat / contact initiation
                 |
ConversationController / MessageController + scopes
                 |
ConversationService / MessageService (injectable)
                 |
Typed Conversation / Message / MessagingResult
                 |
Firebase Auth (UID) + Firestore SDK
                 |
Firestore authorization and integrity rules
```
`MyApp` currently injects auth/profile/contact services, activates contact state on UID changes and disposes controllers. Extend this pattern at 3.6.7, retaining AuthGate and session boundaries. No database operations in widgets. Maintain compatibility with existing mock routes and injected test services. Authentication UID is authoritative; SENTRY ID is a discovery identifier, not a credential.

## Relationships and lifecycle
A saved contact is a directional owner-to-target relationship, not conversation membership. Creation requires the initiator's valid contact to the other registered user; reciprocal contacts are unnecessary. Once created, both participants have equal rights to read and send. Contact removal does not revoke membership, delete messages or block the other participant. Membership and creator are immutable. No third member or ownership transfer. An unrelated user cannot access this conversation, but may initiate a different eligible conversation with their own contact.

One direct conversation per unordered pair is required. Use the proposed deterministic pair of sorted immutable SENTRY IDs, joined with underscore; server-side enforceability remains a gate, not an established feature. See [schema](FIRESTORE_MESSAGING_SCHEMA.md).

## Proposed service contracts
| Service | Operation | Contract |
|---|---|---|
| Conversation | getOrCreateDirectConversation | Authenticate, validate eligible contact for creation, reuse existing participant pair, return confirmed model |
| Conversation | getConversation | Retrieve authorized conversation by ID |
| Conversation | list/watchConversations | Membership-constrained ordered bounded queries |
| Message | sendMessage | Stable operation ID; atomic message create and parent activity update; confirmed result |
| Message | getMessages | Bounded history page with snapshot cursor |
| Message | watchMessages | Latest bounded confirmed window |

Names/signatures are design proposals, not existing APIs. Existing members may reopen a conversation without retaining a contact. Resolve names via directory using matched UID and SENTRY ID; retain ID fallback. Do not read another user's private profile.

## Reliability
Reuse AuthSessionGuard where suitable; reject stale operations on UID change or auth stream failure. Use generation/revision checks for asynchronous results and cancel subscriptions on session/route change. Clear messages, drafts, errors, cursors and pending state across accounts. A committed backend write cannot be undone by client sign-out. Use confirmed server reads and ignore cache-only/pending-write snapshots as authoritative state. Reuse bounded post-commit read recovery (three attempts, 100/200 ms delays) only for confirmed commits, never blindly replay mutations. Uncertain commit outcomes require reconciliation of the same operation ID; no new ID on retry. Scope send locks to operation/session. Distinguish validation failure, authorization denial, transient unavailability, unknown commit outcome and committed-refresh-required. No offline delivery guarantee.

## Query lifecycle
Initial conversation page 30, latest message window 50, older history pages 50. Use stable ordering and snapshot cursors; deduplicate by document ID. Keep previously loaded history when live window moves; reconcile gaps if new arrivals outpace the bounded window. Cancel stale pagination on session changes. Use references for preview retrieval, not duplicated message text.

## FYP2 boundary
Message content remains in messaging storage and is excluded from behavioral ML features. Future telemetry should use minimal event timing and approved behavioral metadata, never passwords, tokens or message contents. Future risk assessments must originate from an authorized inference backend, not arbitrary client risk fields. No telemetry schema or trained model is introduced now. Participant-only access is not E2EE; retention, blocking and abuse controls remain outstanding. Prototype testing uses synthetic accounts and local emulators only.

## Implementation plan
| Stage | Deliverable | Exit gate |
|---|---|---|
| 3.6.1 | Architecture, schema, invariants, ADRs | Approved and documented |
| 3.6.2 | Rules and indexes | Validate canonical key, atomic consistency and access invariants in emulator; preserve existing rules tests |
| 3.6.3 | Conversation model | Typed parsing, validation, identity and equality tests |
| 3.6.4 | Message model | Typed parsing, content and timestamp tests |
| 3.6.5 | Conversation service | Creation/reuse, membership query, observation, concurrency and errors |
| 3.6.6 | Message service | Atomic send, reconciliation, paging, observation and errors |
| 3.6.7 | Controllers/scopes | Session isolation, lifecycle and stale-result tests |
| 3.6.8 | Automated validation | New tests plus affected baseline regression; evidence and defect closure |

Proposed paths: `lib/core/constants/messaging_constants.dart`, `lib/core/utils/conversation_id_generator.dart`, `lib/core/utils/messaging_error_mapper.dart`, `lib/models/{conversation,message,messaging_result}.dart`, `lib/services/{conversation,message}_service.dart`, `lib/providers/{conversation,message}_{controller,scope}.dart`, `integration_test/messaging_flow_test.dart`, new tests under `test/` and `firestore-tests/`, `firestore.rules`, `firestore.indexes.json` and corresponding `firebase.json` index configuration. Exact names may be refined. Preserve existing auth/profile/contact contracts unless a reviewed compatibility issue requires change.

Use fresh disposable `demo-project-sentry` emulator data (Auth 9099, Firestore 8080, dashboard 4000); preserve Phase 3.5 backup separately. Rules tests may clear local data. No deployment, branch merge or production readiness claim.

Related: [schema](FIRESTORE_MESSAGING_SCHEMA.md), [invariants](MESSAGING_SECURITY_INVARIANTS.md), [decisions](MESSAGING_ARCHITECTURE_DECISIONS.md).
