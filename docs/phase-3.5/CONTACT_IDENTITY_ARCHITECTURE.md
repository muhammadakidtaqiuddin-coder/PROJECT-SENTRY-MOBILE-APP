# Contact and identity architecture

**PROJECT SENTRY | FYP1 | Phase 3.5.8-C6**  
**Date:** 29 December 2026 (MYT)  
**Implementation baseline:** `4052b64fe8e076ced6ae855347880f691d91395d` (`feature/firebase-integration`)  
**Status:** Documentation prepared for review; final C7 checkpoint pending.

## 1. Technology and design boundaries
The Flutter/Dart client uses `material_ui ^1.1.0`, `firebase_core ^5.2.0`, `firebase_auth ^7.1.0`, `cloud_firestore ^7.2.0`; the declared Dart SDK constraint is `^3.14.0` (see `pubspec.yaml`; these are constraints, not a claim about exact resolved versions). Firebase Authentication establishes account UID; Firestore stores profile, discovery directory and personal contacts. This phase does not implement backend messaging, behavioral telemetry or trained ML inference.

```text
UI: My Profile | Add Contact | Contacts | removal confirmation
                      |
 Auth/Profile/Contact controllers and inherited scopes
                      |
 FirebaseAuthService | FirebaseUserProfileService | FirebaseContactService
                      |
 Firebase Authentication + Cloud Firestore + Firestore rules
```

`MyApp` accepts injected services for tests. It creates controllers, activates the contact controller from authenticated UID changes, and disposes listeners/controllers. In the full configuration the widget tree is PreferencesScope → AuthScope → UserProfileScope → ProfileSessionBoundary → AuthSessionBoundary → ContactScope → MaterialApp/AuthGate. Auth and profile gates control entry into authenticated screens.

## 2. Logical database model
| Path | Fields | Meaning |
|---|---|---|
| `users/{uid}` | `displayName: string`, `createdAt: timestamp`, `updatedAt: timestamp`, `sentryId: string` | Private registered profile |
| `users/{uid}` (legacy) | Same fields except `sentryId` | Pre-migration private profile |
| `userDirectory/{sentryId}` | `uid: string`, `displayName: string`, `createdAt: timestamp` | Authenticated exact-ID discovery record |
| `users/{uid}/contacts/{contactUid}` | `sentryId: string`, `addedAt: timestamp` | Owner's contact relationship |

Path IDs are not repeated as fields unless shown. Directory creation time is the allocation time, not necessarily the user's original profile creation time. Contact names are resolved from the directory, not stored redundantly in contact documents. A contact is directional: A adding B does not create a contact under B. Removing a contact does not delete either identity. The target's UID is the document key, so duplicate relationships cannot coexist under a single owner.

## 3. Identifier allocation and migration
Canonical form `SNT-XXXX-XXXX-XXXX` has 18 characters and 12 random positions drawn from `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`. The 32-symbol alphabet excludes I, O, 0 and 1. Uniform generation with Dart `Random.secure()` yields a theoretical 60-bit candidate space. Input normalization trims surrounding whitespace and uppercases; internal whitespace is not silently fixed. Validation enforces the canonical regex and length. The ID is a discovery identifier, never an authentication credential.

Creation: obtain current UID, validate display name, generate candidate, check absence in transaction, write profile and directory together with server timestamps; retry collisions up to five allocation attempts. A registered identity is immutable. Legacy migration allocates an ID transactionally, preserves display name and original `createdAt`, updates `updatedAt`, and creates the matching directory. Normal profile updates change the name in both records atomically. Registered reads verify matching UID, ID and name; inconsistent data produces a typed failure rather than a fabricated identity.

## 4. Service contracts
| Interface | Operation | Expected semantics |
|---|---|---|
| UserProfileService | `getProfile()` | Retrieve current profile; migrate legacy profile if needed |
| | `createProfile(displayName:)` | Create profile and directory atomically |
| | `updateProfile(displayName:)` | Synchronize display names; preserve identity |
| | `watchProfile()` | Observe confirmed profile/directory state |
| ContactService | `discoverUser(sentryId:)` | Normalize, validate and retrieve exact directory entry |
| | `addContact(sentryId:)` | Validate owner/target and create private relationship |
| | `getContacts()` | Confirmed list, newest `addedAt` first; UID tie-break ascending |
| | `removeContact(contactUid:)` | Remove selected owner relationship; missing record is failure |
| | `watchContacts()` | Observe current owner's confirmed list |

`ProfileResult` and `ContactResult<T>` represent success or mapped failure. Typed models parse document structure and reject malformed values. Contact creation/removal uses transactions and validates current session. Firestore rules independently constrain allowed writes. A failed discovery does not create a contact. The service returns immutable list snapshots. UI suppresses self-addition and duplicates; rules and transaction behavior provide additional enforcement.

## 5. Reliability and lifecycle
- `AuthSessionGuard` invalidates an operation irreversibly when a different UID is observed, or when the auth stream errors/completes; it also checks current UID before accepting work. It cannot undo a write already committed by the backend.
- `recoverCommittedRead` retries only confirmed post-commit reads, up to three attempts with 100/200 ms delays for transient failures. It does not replay the business mutation. Exhausted transient recovery maps to `committed-refresh-required`; callers refresh observation instead of resubmitting blindly.
- `ObservationRevision` discards stale verification results; profile observation checks profile/directory consistency via a transaction. Contact observation ignores pending writes and cache-only snapshots. Subscriptions are canceled on lifecycle termination.
- `ContactController` clears list/name state on session activation, uses generation/revision checks, resolves names via exact lookups and validates matching identities. A token-based mutation lock avoids overlapping add/remove work. The controller keeps an ID fallback when name lookup fails. Independent changes to another user's directory name are not subscribed to by the contact list; list events or refresh trigger resolution.

## 6. Android environment isolation
| Property | Standard | Acceptance |
|---|---|---|
| Gradle flavor | `standard` | `acceptance` |
| Application ID | `com.projectsentry.project_sentry_mobile_app` | same + `.acceptance` |
| Firebase configuration | development project `project-sentry-dev` | synthetic project `demo-project-sentry` |
| `SENTRY_USE_EMULATORS` | false (default) | true |
| Runtime | normal Firebase initialization | debug only; Auth 127.0.0.1:9099, Firestore 127.0.0.1:8080 |
| Firestore persistence | normal SDK behavior | explicitly disabled |

Startup checks flavor/flag parity, debug-only emulator use and expected demo project. Failure displays a startup error rather than falling back to another project. `firebase.json` binds emulator services and UI to loopback (dashboard 4000). Acceptance-debug manifest allows cleartext traffic for local testing and replaces the application label. Physical-device transport used ADB reverse forwarding; standard debug APK was built but not launched in C5. Release signing is still configured with debug keys in the reviewed Gradle file.

## 7. Source references (immutable baseline)
- [`lib/main.dart`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/lib/main.dart)
- [`lib/core/constants/sentry_id_constants.dart`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/lib/core/constants/sentry_id_constants.dart)
- [`lib/core/utils/sentry_id_generator.dart`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/lib/core/utils/sentry_id_generator.dart)
- [`lib/services/user_profile_service.dart`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/lib/services/user_profile_service.dart)
- [`lib/services/contact_service.dart`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/lib/services/contact_service.dart)
- [`lib/providers/contact_controller.dart`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/lib/providers/contact_controller.dart)
- [`lib/core/utils/auth_session_guard.dart`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/lib/core/utils/auth_session_guard.dart)
- [`lib/core/utils/committed_read_recovery.dart`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/lib/core/utils/committed_read_recovery.dart)
- [`firestore.rules`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/firestore.rules)
- [`firebase.json`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/firebase.json)
- [`android/app/build.gradle.kts`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/android/app/build.gradle.kts)
- [`android/app/src/acceptanceDebug/AndroidManifest.xml`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/android/app/src/acceptanceDebug/AndroidManifest.xml)
- [`pubspec.yaml`](https://github.com/muhammadakidtaqiuddin-coder/PROJECT-SENTRY-MOBILE-APP/blob/4052b64fe8e076ced6ae855347880f691d91395d/pubspec.yaml)
