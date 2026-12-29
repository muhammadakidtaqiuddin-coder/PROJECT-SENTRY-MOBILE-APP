# Phase 3.5 — Engineering handover

**PROJECT SENTRY | FYP1 | Phase 3.5.8-C6**  
**Date:** 29 December 2026 (MYT)  
**Implementation baseline:** `4052b64fe8e076ced6ae855347880f691d91395d` (`feature/firebase-integration`)  
**Status:** Documentation prepared for review; final C7 checkpoint pending.

## 1. Baseline and prerequisites
Implementation baseline: `4052b64fe8e076ced6ae855347880f691d91395d`, feature branch `feature/firebase-integration`. C1–C5 complete. Preserve the final B acceptance backup `SENTRY-Emulator-Backup-3.5.8-B-Final` outside the repository; its export and local verification were tester-confirmed. Keep raw screenshots, terminal logs, APKs and emulator exports outside version control. The final C7 commit should be documentation-only unless additional changes are explicitly reviewed and retested.

## 2. Install C6 package and review
The ZIP contains exactly six Markdown files under `docs/phase-3.5/`. Extract to the repository root. Review any existing same-name files before overwriting; the package does not contain application source, credentials, binaries or backups. From PowerShell in the repository root:

```powershell
$zip = "$env:USERPROFILE\Downloads\SENTRY-3.5.8-C6-Technical-Documentation.zip"
$staging = Join-Path $env:TEMP ("sentry-c6-" + [guid]::NewGuid().ToString())
Expand-Archive -LiteralPath $zip -DestinationPath $staging
Get-ChildItem (Join-Path $staging 'docs\phase-3.5') -File
# Inspect staged Markdown before copying; do not overwrite existing work silently.
$target = Join-Path (Get-Location) 'docs\phase-3.5'
New-Item -ItemType Directory -Path $target -Force | Out-Null
Get-ChildItem (Join-Path $staging 'docs\phase-3.5') -File | ForEach-Object {
    $dest = Join-Path $target $_.Name
    if (Test-Path -LiteralPath $dest) { Write-Warning "Existing file: $dest; review manually" }
    else { Copy-Item -LiteralPath $_.FullName -Destination $dest }
}
git status --short
```

## 3. C7 checkpoint procedure (proposed, not executed)
Confirm the branch and working tree before staging. Inspect the documentation and ensure no unintended source or generated artifact changes are included. The old root phase README is stale; decide whether to update it separately rather than silently overwrite it. If six documents are the only intended changes:

```powershell
git branch --show-current
git --no-pager log -1 --oneline
git status --short
git diff --check
git add -- docs/phase-3.5/PHASE_3.5_COMPLETION_REPORT.md docs/phase-3.5/CONTACT_IDENTITY_ARCHITECTURE.md docs/phase-3.5/PHASE_3.5_TEST_REPORT.md docs/phase-3.5/PHASE_3.5_SECURITY_CONTROLS.md docs/phase-3.5/PHASE_3.5_KNOWN_LIMITATIONS.md docs/phase-3.5/PHASE_3.5_HANDOVER.md
git diff --cached --check
git diff --cached --stat
git diff --cached --name-only
```

Review output first. If expected and authorized, commit and push only the feature branch:

```powershell
git commit -m "docs: consolidate Phase 3.5 validation and handover"
git push origin feature/firebase-integration
git status
git --no-pager log -1 --oneline
```

Record resulting commit and branch synchronization in final validation evidence. Do not merge into main or deploy Firebase. C7 is accepted only after actual successful checkpoint verification. The docs may retain the implementation baseline hash even after a documentation-only commit creates a new HEAD.

## 4. Reproducibility and environment
Use the existing Windows Flutter SDK and Node/Firebase CLI setup. For emulator work, start a fresh local demo session (not the preserved acceptance dataset) after stopping any previous instance. Keep all test clients configured for `demo-project-sentry` only. Auth port 9099; Firestore 8080; UI 4000. Integration tests use the demo fixture and loopback; rules tests may clear local Firestore data. Run tests sequentially, never against live project data. Prior final C1–C5 results need not be rerun for documentation-only changes; any changed executable code or rules require affected regression verification.

```powershell
# From the repository root; emulator terminal (fresh test session)
$env:Path = "C:\Program Files\nodejs;$env:Path"
$env:Path = "$(npm.cmd prefix -g);$env:Path"
firebase.cmd emulators:start --only auth,firestore --project demo-project-sentry
```

In a separate terminal, use the existing final validation commands as needed:

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter test integration_test/contact_flow_test.dart -d windows
flutter test integration_test/expanded_contact_flow_test.dart -d windows
npm.cmd --prefix firestore-tests test
flutter build apk --debug --flavor standard --dart-define=SENTRY_USE_EMULATORS=false
```

Check each command's exit code before continuing; do not interpret expected output as proof of success. For manual acceptance use the separate acceptance debug flavor with emulator flag true and the current authorized device's loopback forwarding. Do not run standard flavor merely to validate compilation; it uses the normal Firebase development project. To recover the saved acceptance state later, stop the disposable emulator and import the preserved backup using the same demo project. Do not overwrite the backup with regression data.

## 5. Phase 3.6 entry plan (proposed, not implemented)
| Subphase | Objective / decision |
|---|---|
| 3.6.1 | Define conversation architecture, participant membership, identity references and message lifecycle |
| 3.6.2 | Extend Firestore rules and negative/positive emulator coverage for the agreed schema |
| 3.6.3 | Implement typed conversation model |
| 3.6.4 | Implement typed message model |
| 3.6.5 | Implement conversation service with authenticated membership checks |
| 3.6.6 | Implement message service and authoritative timestamps |
| 3.6.7 | Connect controllers/scopes to auth lifecycle and confirmed observations |
| 3.6.8 | Run service integration and rules regression, record evidence |

Do not assume a contact relationship grants unrestricted read/write access to a conversation. Explicitly define membership policy, sender attribution, duplicate send handling, ordering, pagination, atomic metadata consistency, error recovery and account switching. Keep the existing profile/contact interfaces stable unless a reviewed architecture change requires otherwise. Treat this as proposed design work; current default-deny rules do not authorize new message collections.

## 6. Remaining FYP1/FYP2 boundary
After 3.6, planned FYP1 work includes 3.7 real-time messaging UI, 3.8 Firestore security validation and 3.9 two-device validation. The current prototype has simulated risk UI; FYP2 will introduce privacy-preserving behavioral telemetry and ML-backed risk assessment. Keep message contents separate from any future behavioral feature pipeline. This handover does not change the official project schedule or claim completion of the FYP1 milestone.

## 7. Handover acceptance
Confirm six documents reviewed and copied, B evidence and backup preserved, C1–C5 outputs retained, C7 commit and synchronization verified, and remaining risks acknowledged. Only then mark Phase 3.5 formally complete and begin 3.6.
