# Phase 3.5 — Verification and test report

**PROJECT SENTRY | FYP1 | Phase 3.5.8-C6**  
**Date:** 29 December 2026 (MYT)  
**Implementation baseline:** `4052b64fe8e076ced6ae855347880f691d91395d` (`feature/firebase-integration`)  
**Status:** Documentation prepared for review; final C7 checkpoint pending.

## 1. Test basis and environment
Baseline `4052b64`; final regression date 29 December 2026. Windows PowerShell and Flutter Windows desktop integration runner; physical Android acceptance on HONOR MRK NX1 with local Firebase Auth/Firestore emulators under `demo-project-sentry`. Standard Android debug compilation is distinct from emulator acceptance. Tests were run by the developer; this report consolidates supplied results, not an independently executed test run.

## 2. Final regression register
| Gate | Execution evidence | Actual result | Verdict |
|---|---|---|---|
| C1 | Git status/log, Dart format, analyzer, diff check | clean, branch synchronized at reported checkpoint; 137 files/0 changed; analyzer 0; no whitespace output | PASS |
| C2 | `flutter test` (twice) | 682/682; 35 s then 30 s | PASS |
| C3 | original integration on Windows | 1/1; 178.6 s build, ~1 s test; exit 0 | PASS with linker warnings |
| C3 | expanded integration on Windows | 41/41; 12.6 s build, ~6 s test; exit 0 | PASS |
| C4 | Node Firestore rules suite | 50/50, 0 fail/cancel/skip/todo; 4737.5092 ms; exit 0 | PASS |
| C5 | standard debug APK build (twice) | 57.2 s then 6.5 s; exit 0; APK exists and hash recorded | PASS |

Fresh automated aggregate: 682 + 1 + 41 + 50 = 774 passes. No failures reported. C1–C2 terminal transcript (turn86file0), C3 transcript (turn87file0, final lines), C4 transcript (turn88file0, lines 130–139), and C5 pasted output were the evidence reviewed. These identifiers refer to the project conversation, not files intended to exist in the Git repository.

## 3. Integration coverage
| IDs | Count | Scope |
|---|---:|---|
| Original | 1 | Demo emulator identity/contact lifecycle |
| ID01–ID10 | 10 | New identity, atomic records, duplicate profile, collision retry/exhaustion, legacy migration/preserved creation, repeat stability, retained identity, missing directory rejection |
| PS01–PS07 | 7 | Synchronized name, stable ID/timestamps, invalid name, unauthenticated update, inconsistent directory |
| CT01–CT16 | 16 | Discovery/normalization, invalid/unknown ID, addition, self/duplicate/unregistered rejection, empty/multiple lists, immutability, removal/missing/invalid UID, re-addition, directional relationship |
| SO01–SO08 | 8 | Unauthenticated operations, confirmed profile/contact stream, add/remove events, account switch, cancellation and malformed data safe failure |

C3 transcript confirms all listed IDs; missing PDB warnings are native dependency debug-symbol warnings, not a failed regression. Cancellation tests establish observed delivery behavior, not a proof of native resource deallocation. No comprehensive network fault-injection test is claimed.

## 4. Rules coverage
CS-T01–CS-T50 cover owner/unauthenticated profile access, atomic allocation and migration, restricted discovery, personal contacts, integrity constraints and default-deny. Expected negative authorization assertions generate `PERMISSION_DENIED`; final summary is authoritative for test success. The log also shows some negative cases classified by Firestore as update denials rather than creates (e.g. CS-T21, CS-T33). Treat those results as passed assertions for the existing fixtures, not independent proof of every possible create-branch predicate; refine isolated fixtures in Phase 3.8. The rules source itself was inspected separately.

## 5. Physical Android acceptance register
| ID | Description | Accepted result | Date | Evidence/qualification |
|---|---|---|---|---|
| PA01 | New account identity allocation | PASS | 2026-12-22 | Alpha profile and directory; original setup/auth UI not available |
| PA02 | Legacy identity migration | PASS | 2026-12-22 | Before/after profile, auth and directory; bypass user-confirmed |
| PA03 | My Profile SENTRY ID display | PASS | 2026-12-29 | UI, profile, directory |
| PA04 | Clipboard functionality | PASS | 2026-12-29 | Copy confirmation and Notes paste |
| PA05 | Contact navigation | PASS | 2026-12-29 | Empty list, add screen, authenticated home |
| PA06 | Valid contact discovery | PASS | 2026-12-29 | Alpha result; no independent write check |
| PA07 | Invalid and unknown identity rejection | PASS | 2026-12-29 | Malformed SNT-1233 and unregistered ZZZZ ID |
| PA08 | Self-contact rejection | PASS | 2026-12-29 | Disabled control and warning; backend not separately retested |
| PA09 | Contact addition | PASS | 2026-12-29 | UI, owner contact document, target profile |
| PA10 | Duplicate contact prevention | PASS | 2026-12-29 | Disabled button user-confirmed; single entry and unchanged timestamp |
| PA11 | Contact name resolution | PASS | 2026-12-29 | Two contacts; refresh user-confirmed |
| PA12 | Contact removal confirmation | PASS | 2026-12-29 | Beta cancellation, Alpha removal; no immediate post-cancel DB capture |
| PA13 | Contact re-addition | PASS | 2026-12-29 | Alpha recreated 11:43:53; Beta unchanged 11:35:36 |
| PA14 | Application restart persistence | PASS (retest) | 2026-12-29 | Blackout retest; revised timestamps Alpha 12:01:02, Beta 12:01:29; restart/session confirmed by user |
| PA15 | Account-switch isolation | PASS | 2026-12-29 | Empty and restored lists; account identity, transient leakage and DB checks user-confirmed |
| PA16 | Light and dark theme compatibility | PASS | 2026-12-29 | Eight interface captures; search, cancellation and data integrity user-confirmed; not formal accessibility audit |

16/16 accepted. PA14 is a controlled retest after power interruption, not offline or backend restart persistence validation. PA16 is visual compatibility and tester-confirmed functionality, not formal accessibility verification.

## 6. Standard APK artifact record
- Path: `build/app/outputs/flutter-apk/app-standard-debug.apk`
- Build: `assembleStandardDebug`, emulator flag false; 165,957,295 bytes (~158.27 MiB)
- Last write time: 29 December 2026, 12:53:11 PM (reported local time)
- SHA-256 (developer terminal): `C5D2B81DD93003A915AEBA7783251F8DD8764D0FC155F9659339D098E235C8D2`

The APK bytes were not provided, so the checksum is recorded, not independently recomputed. Debug compilation does not validate standard runtime, release signing or live deployment.

## 7. Evidence storage and traceability
Keep raw evidence outside Git under `Testing Evidence/Phase 3.5 - Contact and Identity Management/`. The B archive contains 65 files (60 evidence entries and five registers/readme); its CRC and all 60 SHA-256 entries were independently rechecked during C6. B6 local extraction and final backup were tester-confirmed. The following final logs were requested and their terminal recording operations reported; local files are not independently inspected:

| Folder `08 Final Validation` filename | Evidence |
|---|---|
| `C1-E01-Git-Status.txt` | Clean/synchronized tree |
| `C1-E02-Git-Checkpoint.txt` | Commit |
| `C1-E03-Dart-Formatting.txt` | Formatting |
| `C1-E04-Flutter-Analysis.txt` | Analyzer |
| `C1-E05-Whitespace-Validation.txt` | Empty output expected if no errors |
| `C2-E01-Flutter-Regression.txt` | 682 tests |
| `C3-E01-Contact-Flow-Integration.txt` | Original integration |
| `C3-E02-Expanded-Integration.txt` | Expanded integration |
| `C4-E01-Firestore-Rules-Regression.txt` | Rules suite |
| `C5-E01-Standard-Android-Build.txt` | Standard debug build |
| `C5-E02-APK-Integrity.txt` | Reported hash |

The displayed exit codes in the terminal may not be inside the Tee log itself. Retain original submitted transcripts as supporting evidence. See the [limitations register](PHASE_3.5_KNOWN_LIMITATIONS.md) for unavailable captures. The 95 earlier manual tests are historical (37 authentication + 58 profile); together with 16 physical acceptance tests they total 111. Combined inventory 885 is not a claim of unique test requirements or measured code coverage.
