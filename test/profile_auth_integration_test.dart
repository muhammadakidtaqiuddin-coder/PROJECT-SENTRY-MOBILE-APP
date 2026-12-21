import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/main.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';
import 'package:project_sentry_mobile_app/models/profile_result.dart';
import 'package:project_sentry_mobile_app/models/user_profile.dart';

import 'package:project_sentry_mobile_app/navigation/auth_gate.dart';

import 'package:project_sentry_mobile_app/providers/auth_controller.dart';
import 'package:project_sentry_mobile_app/providers/auth_scope.dart';
import 'package:project_sentry_mobile_app/providers/user_profile_controller.dart';
import 'package:project_sentry_mobile_app/providers/user_profile_scope.dart';

import 'package:project_sentry_mobile_app/screens/auth/auth_session_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';

import 'package:project_sentry_mobile_app/screens/profile/profile_setup_screen.dart';
import 'package:project_sentry_mobile_app/screens/profile/profile_loading_screen.dart';
import 'package:project_sentry_mobile_app/screens/profile/profile_unavailable_screen.dart';

import 'auth_controller_test.dart' show FakeAuthService;

import 'user_profile_service_test.dart' show FakeUserProfileService;

// ==========================================
// TEST CONSTANTS
// ==========================================

const firstUid = 'test_user_001';

const secondUid = 'test_user_002';

const firstUser = AuthUser(uid: firstUid, email: 'first@example.com');

const secondUser = AuthUser(uid: secondUid, email: 'second@example.com');

const setupNameKey = Key('profile_setup_display_name');

const setupSubmitKey = Key('profile_setup_submit_button');

const setupLogoutKey = Key('profile_setup_logout_button');

const recoveryRetryKey = Key('profile_unavailable_retry_button');

const recoveryLogoutKey = Key('profile_unavailable_logout_button');

// ==========================================
// INTEGRATION TEST PROFILE SERVICE
// ==========================================

class IntegrationProfileService extends FakeUserProfileService {
  int retrievalRequests = 0;

  Completer<ProfileResult>? pendingRetrieval;

  @override
  Future<ProfileResult> getProfile() async {
    retrievalRequests++;

    final pending = pendingRetrieval;

    if (pending != null) {
      return pending.future;
    }

    return super.getProfile();
  }
}

// ==========================================
// INTEGRATION TESTS
// ==========================================

void main() {
  late FakeAuthService authService;

  late IntegrationProfileService profileService;

  setUp(() {
    authService = FakeAuthService();

    profileService = IntegrationProfileService();

    profileService.currentUid = null;
  });

  tearDown(() async {
    await authService.dispose();

    await profileService.dispose();
  });

  // ========================================
  // TEST HELPERS
  // ========================================

  Future<void> launchApplication(
    WidgetTester tester, {
    bool includeProfileService = true,
  }) async {
    await tester.pumpWidget(
      MyApp(
        authService: authService,
        profileService: includeProfileService ? profileService : null,
      ),
    );

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.pump();
    });

    await tester.pump();
  }

  Future<void> authenticate(
    WidgetTester tester,
    AuthUser? user, {
    bool settle = true,
  }) async {
    await tester.runAsync(() async {
      profileService.currentUid = user?.uid;

      authService.emitUser(user);

      await Future<void>.delayed(Duration.zero);
    });

    await tester.pump();

    if (settle) {
      await tester.pumpAndSettle();
    }
  }

  UserProfileController readProfileController(WidgetTester tester) {
    final context = tester.element(find.byType(AuthGate).first);

    return UserProfileScope.read(context);
  }

  AuthController readAuthController(WidgetTester tester) {
    final context = tester.element(find.byType(AuthGate).first);

    return AuthScope.read(context);
  }

  Future<void> seedProfile({required String uid, required String name}) async {
    final previousUid = profileService.currentUid;

    profileService.currentUid = uid;

    await profileService.createProfile(displayName: name);

    profileService.currentUid = previousUid;
  }

  Future<void> tapButton(WidgetTester tester, Key key) async {
    final finder = find.byKey(key);

    await tester.ensureVisible(finder);

    await tester.tap(finder);

    await tester.pumpAndSettle();
  }

  group('Authentication and profile integration', () {
    // ======================================
    // PI01
    // ======================================

    testWidgets('Unauthenticated user remains on login screen', (tester) async {
      await launchApplication(tester);

      await authenticate(tester, null);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(profileService.retrievalRequests, 0);

      expect(readProfileController(tester).status, UserProfileStatus.inactive);
    });

    // ======================================
    // PI02
    // ======================================

    testWidgets('Authentication activates profile retrieval', (tester) async {
      await launchApplication(tester);

      await authenticate(tester, firstUser);

      final controller = readProfileController(tester);

      expect(controller.activeUid, firstUid);

      expect(profileService.retrievalRequests, 1);

      expect(controller.requiresProfileSetup, isTrue);
    });

    // ======================================
    // PI03
    // ======================================

    testWidgets('Displays loading screen during pending retrieval', (
      tester,
    ) async {
      final pending = Completer<ProfileResult>();

      profileService.pendingRetrieval = pending;

      await launchApplication(tester);

      await authenticate(tester, firstUser, settle: false);

      await tester.pump();

      expect(find.byType(ProfileLoadingScreen), findsOneWidget);

      expect(find.byType(ProfileSetupScreen), findsNothing);

      await tester.runAsync(() async {
        profileService.pendingRetrieval = null;

        pending.complete(const ProfileResult.success());

        await Future<void>.delayed(Duration.zero);
      });

      await tester.pumpAndSettle();

      expect(find.byType(ProfileSetupScreen), findsOneWidget);
    });

    // ======================================
    // PI04
    // ======================================

    testWidgets('Missing profile displays first-time setup', (tester) async {
      await launchApplication(tester);

      await authenticate(tester, firstUser);

      expect(find.byType(ProfileSetupScreen), findsOneWidget);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);
    });

    // ======================================
    // PI05
    // ======================================

    testWidgets('Existing profile bypasses first-time setup', (tester) async {
      await seedProfile(uid: firstUid, name: 'Existing User');

      await launchApplication(tester);

      await authenticate(tester, firstUser);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.byType(ProfileSetupScreen), findsNothing);

      expect(
        readProfileController(tester).profile?.displayName,
        'Existing User',
      );
    });

    // ======================================
    // PI06
    // ======================================

    testWidgets('Profile creation transitions automatically', (tester) async {
      await launchApplication(tester);

      await authenticate(tester, firstUser);

      await tester.enterText(find.byKey(setupNameKey), 'New Sentry User');

      await tapButton(tester, setupSubmitKey);

      expect(find.byType(ProfileSetupScreen), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(
        readProfileController(tester).profile?.displayName,
        'New Sentry User',
      );
    });

    // ======================================
    // PI07
    // ======================================

    testWidgets('Failed retrieval displays recovery screen', (tester) async {
      profileService.simulateNetworkFailure = true;

      await launchApplication(tester);

      await authenticate(tester, firstUser);

      expect(find.byType(ProfileUnavailableScreen), findsOneWidget);

      expect(find.byType(ProfileSetupScreen), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);
    });

    // ======================================
    // PI08
    // ======================================

    testWidgets('Retry recovers missing profile', (tester) async {
      profileService.simulateNetworkFailure = true;

      await launchApplication(tester);

      await authenticate(tester, firstUser);

      profileService.simulateNetworkFailure = false;

      await tapButton(tester, recoveryRetryKey);

      expect(find.byType(ProfileSetupScreen), findsOneWidget);

      expect(profileService.retrievalRequests, 2);
    });

    // ======================================
    // PI09
    // ======================================

    testWidgets('Retry recovers existing profile', (tester) async {
      await seedProfile(uid: firstUid, name: 'Recovered User');

      profileService.simulateNetworkFailure = true;

      await launchApplication(tester);

      await authenticate(tester, firstUser);

      expect(find.byType(ProfileUnavailableScreen), findsOneWidget);

      profileService.simulateNetworkFailure = false;

      await tapButton(tester, recoveryRetryKey);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(
        readProfileController(tester).profile?.displayName,
        'Recovered User',
      );
    });

    // ======================================
    // PI10
    // ======================================

    testWidgets('Logout from setup clears profile session', (tester) async {
      await launchApplication(tester);

      await authenticate(tester, firstUser);

      final controller = readProfileController(tester);

      await tapButton(tester, setupLogoutKey);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(controller.activeUid, isNull);

      expect(controller.profile, isNull);

      expect(controller.status, UserProfileStatus.inactive);
    });

    // ======================================
    // PI11
    // ======================================

    testWidgets('Logout from recovery clears profile session', (tester) async {
      profileService.simulateNetworkFailure = true;

      await launchApplication(tester);

      await authenticate(tester, firstUser);

      final controller = readProfileController(tester);

      await tapButton(tester, recoveryLogoutKey);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(controller.activeUid, isNull);

      expect(controller.profile, isNull);

      expect(controller.status, UserProfileStatus.inactive);
    });

    // ======================================
    // PI12
    // ======================================

    testWidgets('Account switching isolates profile information', (
      tester,
    ) async {
      await seedProfile(uid: firstUid, name: 'First Account');

      await seedProfile(uid: secondUid, name: 'Second Account');

      await launchApplication(tester);

      await authenticate(tester, firstUser);

      final controller = readProfileController(tester);

      expect(controller.profile?.displayName, 'First Account');

      await authenticate(tester, secondUser);

      expect(controller.activeUid, secondUid);

      expect(controller.profile?.uid, secondUid);

      expect(controller.profile?.displayName, 'Second Account');

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);
    });

    // ======================================
    // PI13
    // ======================================

    testWidgets('Delayed retrieval cannot restore previous session', (
      tester,
    ) async {
      final pending = Completer<ProfileResult>();

      profileService.pendingRetrieval = pending;

      await launchApplication(tester);

      await authenticate(tester, firstUser, settle: false);

      final controller = readProfileController(tester);

      await authenticate(tester, null);

      final timestamp = DateTime.utc(2026, 12, 21);

      profileService.pendingRetrieval = null;

      pending.complete(
        ProfileResult.success(
          profile: UserProfile(
            uid: firstUid,
            displayName: 'Previous Account',
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(controller.activeUid, isNull);

      expect(controller.profile, isNull);

      expect(controller.status, UserProfileStatus.inactive);

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    // ======================================
    // PI14
    // ======================================

    testWidgets('Initial authenticated event activates profile retrieval', (
      tester,
    ) async {
      await seedProfile(uid: firstUid, name: 'Restored User');

      await launchApplication(tester);

      // Simulate Firebase emitting a restored
      // authenticated session at application startup.
      await authenticate(tester, firstUser);

      expect(profileService.retrievalRequests, 1);

      expect(
        readProfileController(tester).profile?.displayName,
        'Restored User',
      );

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);
    });

    // ======================================
    // PI15
    // ======================================

    testWidgets('Authentication operation changes do not duplicate retrieval', (
      tester,
    ) async {
      await launchApplication(tester);

      await authenticate(tester, firstUser);

      final authController = readAuthController(tester);

      expect(profileService.retrievalRequests, 1);

      await authController.sendPasswordReset(email: 'first@example.com');

      await tester.pumpAndSettle();

      authController.clearResult();

      await tester.pumpAndSettle();

      expect(profileService.retrievalRequests, 1);

      expect(readProfileController(tester).activeUid, firstUid);
    });

    // ======================================
    // PI16
    // ======================================

    testWidgets('Account switching hides previous profile during retrieval', (
      tester,
    ) async {
      await seedProfile(uid: firstUid, name: 'Previous User');

      await launchApplication(tester);

      await authenticate(tester, firstUser);

      final controller = readProfileController(tester);

      expect(controller.hasProfile, isTrue);

      final pending = Completer<ProfileResult>();

      profileService.pendingRetrieval = pending;

      await authenticate(tester, secondUser, settle: false);

      await tester.pump();

      expect(controller.activeUid, secondUid);

      expect(controller.profile, isNull);

      expect(find.byType(ProfileLoadingScreen), findsOneWidget);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);

      profileService.pendingRetrieval = null;

      pending.complete(const ProfileResult.success());

      await tester.pumpAndSettle();

      expect(find.byType(ProfileSetupScreen), findsOneWidget);
    });

    // ======================================
    // PI17
    // ======================================

    testWidgets('Authentication-only configuration remains compatible', (
      tester,
    ) async {
      await launchApplication(tester, includeProfileService: false);

      await authenticate(tester, firstUser);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.byType(ProfileSetupScreen), findsNothing);

      expect(profileService.retrievalRequests, 0);
    });

    // ======================================
    // PI18
    // ======================================

    testWidgets('Unavailable authentication clears profile state', (
      tester,
    ) async {
      await seedProfile(uid: firstUid, name: 'Sentry User');

      await launchApplication(tester);

      await authenticate(tester, firstUser);

      final controller = readProfileController(tester);

      expect(controller.hasProfile, isTrue);

      authService.emitError();

      await tester.pumpAndSettle();

      expect(find.byType(AuthSessionErrorScreen), findsOneWidget);

      expect(controller.activeUid, isNull);

      expect(controller.profile, isNull);

      expect(controller.status, UserProfileStatus.inactive);
    });
  });
}
