# Phase 3.5 — Defects, incidents and known limitations

**PROJECT SENTRY | FYP1 | Phase 3.5.8-C6**  
**Date:** 29 December 2026 (MYT)  
**Implementation baseline:** `4052b64fe8e076ced6ae855347880f691d91395d` (`feature/firebase-integration`)  
**Status:** Documentation prepared for review; final C7 checkpoint pending.

## 1. Closed defect register
| ID | Description | Resolution | Status |
|---|---|---|---|
| BUG-3.5.8-A-001 | Integration test analyzer diagnostics | Removed unused variable and corrected lint findings; final analyzer clean | Closed |
| BUG-3.5.8-B-001 | Firebase duplicate-app initialization conflict | Separate acceptance native demo configuration, guarded initialization | Closed |
| BUG-3.5.8-B-002 | Manifest application label conflict | Acceptance-debug manifest label replacement | Closed |

No new functional defect was identified in final C1–C5 logs. This is limited to the recorded Phase 3.5.8 defect register and observed scenarios, not a claim that the entire prototype is defect-free.

## 2. Closed testing incidents
| ID | Date | Incident | Disposition |
|---|---|---|---|
| TI-3.5.8-B-001 | 22 Dec 2026 | Initial legacy fixture UID mismatched authenticated account | Correctly matched Test Legacy fixture introduced; migration accepted. Original incorrect fixture was not treated as a software defect. |
| TI-3.5.8-B-002 | 29 Dec 2026 | Blackout interrupted PA14 | Controlled retest accepted using revised contact baseline. Exact mechanism of recreated/changed timestamps remains unverified; power loss alone does not explain an updated stored timestamp. |

Revised PA14 timestamps (MYT): Alpha 12:01:02 and Beta 12:01:29 on 29 Dec. Tester confirmed restart, restored session and unchanged revised timestamps. This is backend-backed application restart persistence, not offline cache or emulator restart validation.

## 3. Remaining engineering limitations
| Item | Status / impact | Suggested disposition |
|---|---|---|
| Windows `LNK4099` missing PDB files | Non-blocking dependency debug-symbol warnings; native debugging may be limited | Retain logs; revisit if native debugging needed |
| Standard flavor runtime | Only debug compilation and hash recording verified in C5 | Separate authorized runtime/release validation later |
| Release signing | Reviewed Gradle release configuration uses debug signing | Configure proper release signing before distribution |
| Acceptance cleartext | Manifest enables cleartext for acceptance debug application, not a narrowly scoped host exception | Keep debug-only; review network policy before release |
| Contact name freshness | Resolved on list observation/refresh, no independent directory-name subscription | Evaluate UX and listener/read cost in messaging design |
| Confirmed reads | Cache/pending snapshots suppressed; offline availability not guaranteed | Specify offline behavior and network failure UI later |
| Recovery | Bounded post-commit read retry; no full fault injection or automatic reconciliation | Add targeted resilience evaluation if needed |
| Session isolation | Guard/cancellation/generation tested; already committed writes cannot be undone by auth changes | Maintain lifecycle tests for messaging |
| Existing profile editing | Previously noted stale draft on external profile change; not resolved by C6 | Track as inherited limitation, reproduce before remediation |
| Rules fixtures | Some negative assertions hit update denial rather than create branch | Refine fixtures in Phase 3.8 |
| Production assurance | No live rules deployment, runtime verification, formal security/accessibility audit or performance load test in this gate | Separate validation scope |
| Historical README | Root `PHASE-3.5-README.md` retains obsolete candidate description | Review/update separately; this package does not overwrite it |

## 4. Physical evidence capture gaps
The B archive README and acceptance register were reviewed. PA01 original registration/setup/auth UI and original mobile profile captures are unavailable; later PA03 evidence is not substituted as contemporaneous proof. PA02 successful login capture is missing; bypass confirmed. PA06 absence of unintended writes was not separately checked at discovery time. PA08 disabled self-add control was verified at UI level; direct backend behavior is covered separately by automated tests. PA11 refresh was tester-confirmed without separate screenshot. PA12 cancellation targeted Beta rather than Alpha; Alpha was subsequently removed. Immediate post-cancel database state was not separately captured. PA14 original baseline/home/profile/startup supplementary evidence is missing; restart and revised persistence confirmed. PA15 account-switch identities, transient leakage check and database integrity rely partly on tester confirmation. PA16 eight interface screenshots show input screens rather than completed discovery; search, duplicate warning, cancellation, session and records were tester-confirmed. No missing screenshot has been reconstructed.

## 5. Evidence handling and scope
The B archive passed CRC and SHA-256 inventory checks. C1–C4 uploaded terminal transcripts and C5 pasted terminal output establish reported outcomes. The local final evidence files, APK bytes and emulator backup contents were not independently reopened on the developer's machine. The B6 local verification/backup is accepted by tester confirmation. No final release, merge or remote source change has been performed during C6.

## 6. Out of scope / deferred
Real-time Firebase messaging, two-device runtime verification, conversation/message security rules, telemetry collection, trained classifier integration and recipient risk warnings based on actual inference remain later phases. Current simulated risk UI does not demonstrate ML detection accuracy. Do not equate 100% pass rate on defined tests with exhaustive code coverage or general security.
