# Messaging Controllers and Scopes

- Project: PROJECT SENTRY
- Phase: 3.6.7
- Development date: 1 January 2027
- Baseline: `a44c5e986c00fb44cdcf4f710999947a365e6374`

## 1. Purpose and scope

Connect the accepted Firebase conversation and message services to reactive application state. This phase provides the controller and session infrastructure for the future Firebase-backed messaging interface. The existing mock messaging screens remain unchanged.

## 2. Component architecture

| Component | Responsibility |
|---|---|
| `MessagingListState<T>` | Immutable confirmed collection, loading, pagination, continuity and controlled error state |
| `PendingMessage` | Local logical send identity, original text and outcome classification |
| `MessageIdGenerator` | 128-bit secure random identifier for each new logical send |
| `ConversationControllerContract` / `MessageControllerContract` | Reactive controller interfaces |
| `ConversationController` | Confirmed conversation observation, initialization and pagination |
| `MessageController` | Conversation selection, message observation, sending, retry and reconciliation |
| `MessagingHistory<T,C>` | Contiguous history, ordering, identity validation and gap recovery |
| `MessagingScope` | Reactive access through an inherited notifier |
| `MessagingSessionBoundary` | Controller ownership and synchronization with authentication |
| `MyApp` | Service injection and ownership of internally created Firebase services |

The controllers depend on abstract service contracts, not direct Firestore queries. No new package dependencies, Firestore schema fields, security rules or indexes are introduced.

## 3. Reactive collection state

Collection status is idle, loading, ready or failed. A ready empty collection is distinct from initial loading. Collections are defensively copied and exposed as immutable lists. Recoverable pagination errors may retain confirmed records. `hasHistoryGap` indicates unresolved continuity; `canLoadMore` accounts for available continuation or gap recovery.

Conversation pages use a maximum of 30 records; message pages use a maximum of 50. The controllers can retain records from multiple pages.

## 4. Conversation controller

The controller observes confirmed conversation pages for the active account. It delegates direct conversation initialization to `ConversationService`, prevents overlapping local initialization requests and returns typed results. Observation remains authoritative for list contents.

Session, view and pagination revisions suppress obsolete asynchronous results. Membership, record identity and deterministic ordering are validated before publication. Changed mutable conversation windows are rebased and older records are re-read instead of blindly preserving stale activity order.

## 5. Message controller

The controller selects one conversation at a time, checks active membership and observes confirmed messages. Conversation switching invalidates old views and clears their visible history. Pending sends remain associated with the originating conversation during the same authenticated session.

New sends require an initially confirmed ready history, valid text and a stable message identifier. Confirmed `Message` records remain separate from local pending representations. Sender identity and server timestamps remain the service's responsibility.

| Local outcome | Treatment |
|---|---|
| Sending | Track the original identifier and payload |
| Definitive failure | Allow eligible explicit same-ID retry |
| Uncertain outcome | Reconcile original ID; retry only after a confirmed absence result |
| Acknowledged but unconfirmed commit | Read-only reconciliation |
| Identity conflict | Block resubmission |

A matching confirmed observation can resolve a pending send before its original future completes. A conflicting record cannot be overwritten. Session or selection changes suppress obsolete operation results; they cannot undo committed backend mutations.

Pending state and identifier tracking are in memory, not a durable outbox.

## 6. History continuity

`MessagingHistory` validates identifiers and descending timestamp/identifier ordering. For immutable messages it retains a verified overlapping older tail where the live boundary permits it. Disconnected history is not represented as contiguous: the earlier boundary becomes a recovery target and pagination from the latest confirmed cursor can recover the missing range.

Mutable conversation records are revalidated through pagination after live-window changes. Independently retrieved pages are not a single transactional snapshot.

Outstanding requests from obsolete page revisions are discarded. Recoverable errors preserve confirmed data; session invalidation clears account-specific state.

## 7. Authentication and resource lifecycle

`MessagingSessionBoundary` synchronizes both controllers with the authentication controller and is mounted above the authentication-dependent navigation tree. Sign-out or a different account invalidates prior state. Repeated same-UID notifications preserve the selected view; sign-out followed by the same UID establishes a new session.

Authentication stream errors and unexpected completion invalidate authenticated state. The boundary owns and disposes its controllers. `MessagingScope` borrows them; `MyApp` owns internally constructed Firebase services, while injected services are borrowed. Service disposal does not reverse committed writes.

## 8. Validation register

| Dedicated Flutter tests | Cases |
|---|---:|
| State and identifier contracts (MCT-01–18) | 18 |
| Conversation controller (MCT-19–32) | 14 |
| Message controller (MCT-33–52) | 20 |
| History continuity (MCT-53–62) | 10 |
| Scope and session boundary (MCT-63–71) | 9 |
| Total | 71 |

Stage G: 71 controller/state tests + 60 conversation service tests + 73 message service tests = 204 passed.

| Native integration | Result |
|---|---|
| MCI-01: root scope activation and confirmed controller send | Passed |
| MCI-02: sign-out, reauthentication, peer reply and account isolation | Passed |
| MCI-03: conversation switching and confirmed history isolation | Passed |
| MCI-04: native pagination and retention after a live send | Passed |

MCI-04 confirms a 50-message initial window, 51 loaded records after pagination and 52 records after a new confirmed write through another service instance.

All four new scenarios use the actual `MyApp` widget tree, synthetic accounts, Firebase Authentication and Firestore emulators, and a physical Android acceptance build.

Stage G regression: 10 message integration, 8 conversation integration, 41 contact integration and 120 Firestore rules tests passed. Static analysis reported zero issues. Stage F full Flutter regression: 974 passed.

Stage H repeats the full Flutter regression and static analysis before repository synchronization. The final external engineering checkpoint records the actual closure results and commit.

## 9. Cumulative testing inventory

| Category | Cases |
|---|---:|
| Flutter unit and widget | 974 |
| Android integration | 64 |
| Firestore security rules | 120 |
| Automated total | 1158 |
| Historical manual acceptance | 111 |
| Historical total | 1269 |

The inventory counts distinct accepted cases, not repeated executions. Stage G reruns 63 Android integration cases; the previously accepted standalone smoke test is not repeated.

## 10. Evidence and limitations

Evidence is retained outside the Git repository under `Testing Evidence/Phase 3.6 - Firebase Messaging Service/07 Messaging Controllers and Scopes/`. Preserve failed attempts and original-source backups when available. The Stage H manifest covers top-level evidence and any archived evidence inside that directory, excluding the manifest and final checkpoint themselves.

Stage E and G installation safeguards prevented overwriting already-present files. Stage G also required explicit ADB endpoint selection when multiple transports were listed. The final recorded Stage G run passed without requiring a Dart integration correction.

Remaining limitations:

- No durable pending-send outbox or exactly-once guarantee across process restarts.
- History recovery requires explicit pagination and is not transactional across snapshots.
- Offline recovery and independent simultaneous physical-device communication are not exhaustively verified.
- Production index compatibility and production deployment remain unverified.
- End-to-end encryption and Firebase-backed messaging screen integration are outside this phase.
- A permanently invalidated service may require recreation or application restart.

## 11. Handover

Next: Phase 3.6.8 — Messaging Service Validation. Consolidate the service/controller acceptance evidence and verify the remaining service-level requirements before Phase 3.7 integrates the Firebase-backed messaging interface.
