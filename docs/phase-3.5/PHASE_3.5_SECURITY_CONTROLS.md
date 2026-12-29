# Phase 3.5 — Security controls and assurance

**PROJECT SENTRY | FYP1 | Phase 3.5.8-C6**  
**Date:** 29 December 2026 (MYT)  
**Implementation baseline:** `4052b64fe8e076ced6ae855347880f691d91395d` (`feature/firebase-integration`)  
**Status:** Documentation prepared for review; final C7 checkpoint pending.

## 1. Security boundary
Firebase Authentication provides account identity; authorization is enforced in Firestore rules using `request.auth.uid`. The SENTRY ID is an authenticated discovery handle, not a secret, password, session token or substitute for UID ownership. Flutter-side validation and disabled buttons improve usability but are not relied on as the sole authorization boundary. This phase is a prototype foundation, not production security certification.

## 2. Access-control matrix
| Resource | Read | Create | Update | Delete |
|---|---|---|---|---|
| Private profile | Owner get only; list denied | Owner, exact schema and timestamps; registered identity matches directory | Owner, stable creation time/ID; valid legacy transition or synchronized name | Denied |
| Directory | Authenticated exact canonical ID get; list denied | Authenticated owner, matching registered profile after write | Existing owner; stable UID/creation time; name-only change and profile match | Denied |
| Personal contact | Owner get/list | Owner, registered identity, valid target and no self-contact, exact schema/server time | Denied | Owner |
| Other/unmatched paths | Denied | Denied | Denied | Denied |

Source: [`firestore.rules`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/firestore.rules). `existsAfter` and `getAfter` are used for profile/directory and contact identity consistency. This protects atomic state transitions on the defined paths. It does not guarantee administrative writes outside client rules are safe. Rules accept legacy profile creation for compatibility; migration is enforced by application flow before contacts can be created.

## 3. Control-to-evidence mapping
| Control | Mechanism | Verification |
|---|---|---|
| Private profile isolation | UID owner checks, deny collection list | CS-T01–T03, T38–T40 |
| Identity integrity | Secure candidate generation, transaction, immutable ID | ID01–ID10; CS-T05–T14, T37 |
| Restricted discovery | Exact canonical ID read, no list | CT01–CT04; CS-T15–T19, T41–T42 |
| Contact ownership and integrity | Owner check, valid registered references, exact keys, immutable contact record | CT05–CT16; CS-T20–T34, T47–T50 |
| Directory consistency | Owner/name-only update and matching post-write profile | PS01–PS07; CS-T43–T46 |
| Unspecified collection protection | Recursive default deny | CS-T35 |
| Session-aware state | Auth guard, controller generation and stream cancellation | SO01–SO08, PA15, Flutter reliability tests |
| Safe mutation recovery | Bounded confirmed-read retry; no application-level mutation replay | Flutter recovery tests; implementation review |
| Environment separation | Flavor/flag checks, demo project guard, separate app ID | Acceptance build/runtime, PA01–PA16; C5 standard build |

Test IDs refer to existing emulator fixtures. Passing these assertions does not prove exhaustive access-control coverage. Some negative write tests exercised update denial; see the test report.

## 4. Data minimization and privacy
Private profile contains display name and timestamps, plus registered ID. Directory intentionally exposes UID, display name and allocation timestamp to authenticated exact-ID lookups. Contact document contains only target ID and addition time; its document key is target UID. Passwords and authentication tokens are managed by Firebase Auth and are not fields in these Firestore documents. Contact lists remain owner-private. This design minimizes duplication but does not anonymize identities or eliminate discovery abuse. No message content or behavioral telemetry is part of this Phase 3.5 schema.

## 5. Residual security considerations
| Area | Remaining work |
|---|---|
| Account takeover detection | Behavioral telemetry and ML inference are future FYP2 work; existing UI scenarios are simulated |
| Discovery abuse | Exact-ID lookup/list denial is not rate limiting; authorized exact-ID probes remain possible |
| Input validation | Rules check types/length and allowed keys; client normalization is not equivalent to server enforcement of all whitespace/Unicode semantics |
| Identifier generation | Rules validate format and consistency, not proof of secure randomness on every client |
| Auth lifecycle | Account deletion, orphan cleanup, verification/MFA and token lifecycle policy not established by this phase |
| Transport/storage | No claim of end-to-end encryption, certificate pinning or device hardening; acceptance debug allows cleartext for emulator communication |
| Runtime trust | App Check, audit monitoring and production configuration/deployment verification not established |
| Messaging | Participant authorization, sender integrity, conversation/message rules and cross-account isolation must be implemented and tested in subsequent phases |

## 6. Security release gate
Keep all test activity on the isolated demo emulator. Review the actual production/development Firebase rules separately before any authorized deployment. Standard debug build success is not evidence of deployed rules or production runtime security. Phase 3.8 must revisit the rules suite, negative fixture design and cross-resource authorization after messaging is added. Do not claim complete security based on 50 passing rules tests.
