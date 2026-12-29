# Messaging security invariants

**PROJECT SENTRY | FYP1 | Phase 3.6.1 | 29 December 2026 (MYT)**

**Source baseline:** `7d8b2687a07405e7b691dd4577b2fab11434e0d1` (`feature/firebase-integration`); executable baseline `4052b64`. **Status:** architecture approved by project developer; implementation and emulator validation pending.

## Authority and validation boundary
Firebase Authentication establishes UID; Firestore rules enforce backend membership and integrity. UI checks provide usability, not authorization. Existing rules must remain unchanged in behavior for profiles, contacts and directory. No new rules are implemented by this package. Test only against synthetic local emulator data. The table defines expected behavior and proposed acceptance tests; no passing verdict is claimed.

| ID | Required invariant | Acceptance test objective |
|---|---|---|
| MI-01 | Authentication required for all messaging operations | Unauthenticated read/list/create/send denied |
| MI-02 | Exactly two distinct participants | Valid pair accepted; wrong cardinality or repeated identity denied |
| MI-03 | Both participants have valid registered SENTRY identities at creation | Consistent profile/directory pairs accepted; legacy or inconsistent identities denied |
| MI-04 | Creator is authenticated participant | Creator membership and UID attribution verified |
| MI-05 | Creator has valid contact to recipient | One-way relationship accepted; absent relationship denied for new creation |
| MI-06 | Canonical pair identity | Both initiation orders converge; alternate identifiers denied; concurrent creation tested |
| MI-07 | Immutable membership and creation fields | Changes to UIDs, IDs, creator or createdAt denied |
| MI-08 | Participant-only conversation reads | Both members allowed; unrelated user denied |
| MI-09 | Membership-constrained conversation queries | Own bounded membership query succeeds; unrestricted/other-user query denied |
| MI-10 | Existing parent membership required for message creation | Both participants allowed; missing parent or nonmember denied |
| MI-11 | senderUid equals request.auth.uid | Sender attribution enforced independently of client |
| MI-12 | Exact message schema, type and content constraints | Valid text accepted; malformed or extra fields denied |
| MI-13 | Server-authoritative creation timestamps | Server timestamps accepted; fabricated times denied |
| MI-14 | Messages immutable after creation | Updates and deletions denied for all clients |
| MI-15 | Atomic parent activity and newly created message | Valid paired write accepted; inconsistent or incomplete write denied |
| MI-16 | Conversation deletion prohibited | Participant and nonparticipant deletion denied |
| MI-17 | Default deny retained | Existing unrelated collections remain inaccessible; prior 50 rules tests rerun |
| MI-18 | Stale client operations and listeners invalidated on session change | Sign-out, switch, same-UID lifecycle, disposal, pagination and pending-send isolation verified |

MI-01–17 are backend requirements; MI-18 is client lifecycle requirement. Also test message reads independently of conversation reads: exact message retrieval and bounded parent-subcollection query must require membership in the existing parent. No collection-group message query is required.

## Authorization matrix
| Operation | Member with valid contact | Member without contact | Unrelated authenticated user | Guest |
|---|---|---|---|---|
| Create new eligible conversation | Allow | Deny | Only a different eligible pair including self | Deny |
| Read this existing conversation | Allow | Allow | Deny | Deny |
| List own conversations | Allow | Allow | Allow own membership only | Deny |
| Read this conversation's messages | Allow | Allow | Deny | Deny |
| Send as self to this conversation | Allow | Allow | Deny | Deny |
| Modify participant fields | Deny | Deny | Deny | Deny |
| Edit/delete existing message | Deny | Deny | Deny | Deny |
| Delete conversation | Deny | Deny | Deny | Deny |

All allowed operations assume required schema, timestamps and atomicity. Creator has no extra privilege. Removing a contact does not revoke access or act as blocking.

## Integrity and reliability gates
Before accepting rules implementation, demonstrate canonical ordering and uniqueness enforceability, exact field whitelists, consistent paired identity checks, independent read and query authorization, newly created message references and two-way atomicity. Confirm access-call budget within Firestore constraints using actual test runs. Include isolated test fixtures that exercise the intended operation rather than accidentally testing an unrelated denial. Check concurrency and timestamp ties in integration tests; no security guarantee from UI-only assertions. Retain default-deny outside explicitly authorized paths. If canonical key or atomic contract fails, revise architecture before service implementation rather than relaxing the invariant silently.

Client confirmation must use server-authoritative state. Pending/cache-only snapshots cannot constitute delivery confirmation. Stable operation ID permits reconciliation after ambiguous failure; committed read recovery cannot replay the mutation. Stale operations cannot populate another account's controller. Server-committed writes cannot be rolled back simply by signing out.

## Residual risks and scope
No E2EE, blocking/reporting, rate limiting, comprehensive abuse prevention, account deletion/retention lifecycle, or production audit is established. A compromised authenticated account can act with its granted permissions; ATO inference is a future FYP2 concern. Directory exact lookup exposes limited identity data to authenticated accounts; membership IDs must not be treated as secrets. No message content in behavioral inference. Standard Android build was validated previously, not production runtime. Rules/emulator acceptance is not security certification.

Related: [schema](FIRESTORE_MESSAGING_SCHEMA.md), [architecture](MESSAGING_ARCHITECTURE.md), [ADRs](MESSAGING_ARCHITECTURE_DECISIONS.md).
