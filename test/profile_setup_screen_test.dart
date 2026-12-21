import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';
import 'package:project_sentry_mobile_app/models/profile_result.dart';
import 'package:project_sentry_mobile_app/models/user_profile.dart';

import 'package:project_sentry_mobile_app/providers/auth_controller.dart';
import 'package:project_sentry_mobile_app/providers/auth_scope.dart';
import 'package:project_sentry_mobile_app/providers/user_profile_controller.dart';
import 'package:project_sentry_mobile_app/providers/user_profile_scope.dart';

import 'package:project_sentry_mobile_app/screens/profile/profile_setup_screen.dart';

import 'auth_controller_test.dart' show FakeAuthService;

import 'user_profile_service_test.dart' show FakeUserProfileService;

// ==========================================
// TEST CONSTANTS
// ==========================================

const testUid = 'test_user_001';

const testUser = AuthUser(uid: testUid, email: 'profile@example.com');

const nameFieldKey = Key('profile_setup_display_name');

const submitButtonKey = Key('profile_setup_submit_button');

const errorMessageKey = Key('profile_setup_error_message');

const refreshButtonKey = Key('profile_setup_refresh_button');

const logoutButtonKey = Key('profile_setup_logout_button');

// ==========================================
// FAKE PROFILE SERVICE
// ==========================================

class SetupTestProfileService extends FakeUserProfileService {
  int creationRequests = 0;

  String? submittedName;

  Completer<ProfileResult>? pendingCreation;

  @override
  Future<ProfileResult> createProfile({required String displayName}) async {
    creationRequests++;

    submittedName = displayName;

    final pending = pendingCreation;

    if (pending != null) {
      return pending.future;
    }

    return super.createProfile(displayName: displayName);
  }
}

// ==========================================
// FAKE AUTHENTICATION SERVICE
// ==========================================

class SetupTestAuthService extends FakeAuthService {
  int signOutRequests = 0;

  bool failSignOut = false;

  @override
  Future<AuthResult> signOut() async {
    signOutRequests++;

    if (failSignOut) {
      return const AuthResult.failure(
        code: 'network-request-failed',
        description: 'Unable to log out.',
      );
    }

    return super.signOut();
  }
}

// ==========================================
// WIDGET TESTS
// ==========================================

void main() {
  late SetupTestProfileService profileService;

  late SetupTestAuthService authService;

  late UserProfileController profileController;

  late AuthController authController;

  setUp(() {
    profileService = SetupTestProfileService();

    authService = SetupTestAuthService();

    profileController = UserProfileController(service: profileService);

    authController = AuthController(service: authService);
  });

  tearDown(() async {
    await profileController.clearSession();

    profileController.dispose();

    authController.dispose();

    await profileService.dispose();

    await authService.dispose();
  });

  // ========================================
  // TEST HELPERS
  // ========================================

  Future<void> launchScreen(
    WidgetTester tester, {
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    await tester.runAsync(() async {
      authService.emitUser(testUser);

      await profileController.activateSession(testUid);
    });

    await tester.pumpWidget(
      AuthScope(
        controller: authController,
        child: UserProfileScope(
          controller: profileController,
          child: MaterialApp(
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            themeMode: themeMode,
            home: const ProfileSetupScreen(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
  }

  Future<void> submitProfile(WidgetTester tester, String name) async {
    await tester.enterText(find.byKey(nameFieldKey), name);

    await tester.ensureVisible(find.byKey(submitButtonKey));

    await tester.tap(find.byKey(submitButtonKey));

    await tester.pumpAndSettle();
  }

  Future<void> tapLogout(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(logoutButtonKey));

    await tester.tap(find.byKey(logoutButtonKey));

    await tester.pumpAndSettle();
  }

  group('ProfileSetupScreen', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Displays profile setup interface', (tester) async {
      await launchScreen(tester);

      expect(find.text('Set up your profile'), findsOneWidget);

      expect(find.byKey(nameFieldKey), findsOneWidget);

      expect(find.byKey(submitButtonKey), findsOneWidget);

      expect(find.byKey(logoutButtonKey), findsOneWidget);
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('Rejects empty display name', (tester) async {
      await launchScreen(tester);

      await submitProfile(tester, '');

      expect(find.text('Please enter your display name.'), findsOneWidget);

      expect(profileService.creationRequests, 0);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('Rejects display name shorter than two characters', (
      tester,
    ) async {
      await launchScreen(tester);

      await submitProfile(tester, 'A');

      expect(
        find.text(
          'Display name must contain between '
          '2 and 50 characters.',
        ),
        findsOneWidget,
      );

      expect(profileService.creationRequests, 0);
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('Rejects display name longer than fifty characters', (
      tester,
    ) async {
      await launchScreen(tester);

      final excessiveName = List.filled(51, 'A').join();

      await submitProfile(tester, excessiveName);

      expect(
        find.text(
          'Display name must contain between '
          '2 and 50 characters.',
        ),
        findsOneWidget,
      );

      expect(profileService.creationRequests, 0);
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('Creates profile using valid display name', (tester) async {
      await launchScreen(tester);

      await submitProfile(tester, 'Sentry User');

      expect(profileService.creationRequests, 1);

      expect(profileController.hasProfile, isTrue);

      expect(profileController.profile?.displayName, 'Sentry User');

      expect(find.text('Profile Created'), findsOneWidget);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('Normalises surrounding display name whitespace', (
      tester,
    ) async {
      await launchScreen(tester);

      await submitProfile(tester, '  Sentry User  ');

      expect(profileService.submittedName, 'Sentry User');

      expect(profileController.profile?.displayName, 'Sentry User');
    });

    // ======================================
    // TEST 07
    // ======================================

    testWidgets('Displays profile creation failure', (tester) async {
      await launchScreen(tester);

      profileService.simulateNetworkFailure = true;

      await submitProfile(tester, 'Sentry User');

      expect(find.byKey(errorMessageKey), findsOneWidget);

      expect(
        find.text(
          'Unable to connect. Check your internet '
          'connection and try again.',
        ),
        findsOneWidget,
      );

      expect(profileController.requiresProfileSetup, isTrue);
    });

    // ======================================
    // TEST 08
    // ======================================

    testWidgets('Allows retry after profile creation failure', (tester) async {
      await launchScreen(tester);

      profileService.simulateNetworkFailure = true;

      await submitProfile(tester, 'Sentry User');

      expect(find.byKey(errorMessageKey), findsOneWidget);

      profileService.simulateNetworkFailure = false;

      await submitProfile(tester, 'Sentry User');

      expect(profileService.creationRequests, 2);

      expect(profileController.hasProfile, isTrue);

      expect(find.byKey(errorMessageKey), findsNothing);
    });

    // ======================================
    // TEST 09
    // ======================================

    testWidgets('Displays loading state and prevents duplicate submission', (
      tester,
    ) async {
      await launchScreen(tester);

      final completer = Completer<ProfileResult>();

      profileService.pendingCreation = completer;

      await tester.enterText(find.byKey(nameFieldKey), 'Sentry User');

      await tester.ensureVisible(find.byKey(submitButtonKey));

      await tester.tap(find.byKey(submitButtonKey));

      // Do not use pumpAndSettle while the
      // indeterminate progress indicator is active.
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final button = tester.widget<FilledButton>(find.byKey(submitButtonKey));

      expect(button.onPressed, isNull);

      final logoutButton = tester.widget<TextButton>(
        find.byKey(logoutButtonKey),
      );

      expect(logoutButton.onPressed, isNull);

      await tester.tap(find.byKey(submitButtonKey), warnIfMissed: false);

      await tester.pump();

      expect(profileService.creationRequests, 1);

      final timestamp = DateTime.utc(2026, 12, 21);

      completer.complete(
        ProfileResult.success(
          profile: UserProfile(
            uid: testUid,
            displayName: 'Sentry User',
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);

      expect(profileController.hasProfile, isTrue);
    });

    // ======================================
    // TEST 10
    // ======================================

    testWidgets('Allows authenticated user to log out', (tester) async {
      await launchScreen(tester);

      await tapLogout(tester);

      expect(authService.signOutRequests, 1);

      expect(authController.isAuthenticated, isFalse);
    });

    // ======================================
    // TEST 11
    // ======================================

    testWidgets('Displays logout failure without losing setup state', (
      tester,
    ) async {
      await launchScreen(tester);

      authService.failSignOut = true;

      await tapLogout(tester);

      expect(authService.signOutRequests, 1);

      expect(find.text('Unable to log out.'), findsOneWidget);

      expect(authController.isAuthenticated, isTrue);

      expect(profileController.requiresProfileSetup, isTrue);
    });

    // ======================================
    // TEST 12
    // ======================================

    testWidgets('Recovers an existing profile through status refresh', (
      tester,
    ) async {
      await launchScreen(tester);

      // Simulate a profile created outside this screen.
      await tester.runAsync(() async {
        await profileService.createProfile(displayName: 'Recovered User');
      });

      // The observation stream may already have
      // delivered the recovered profile.
      await tester.pumpAndSettle();

      if (!profileController.hasProfile) {
        await tester.ensureVisible(find.byKey(refreshButtonKey));

        await tester.tap(find.byKey(refreshButtonKey));

        await tester.pumpAndSettle();
      }

      expect(profileController.hasProfile, isTrue);

      expect(profileController.profile?.displayName, 'Recovered User');
    });

    // ======================================
    // TEST 13
    // ======================================

    testWidgets('Supports dark mode', (tester) async {
      await launchScreen(tester, themeMode: ThemeMode.dark);

      expect(find.text('Set up your profile'), findsOneWidget);

      expect(find.byKey(nameFieldKey), findsOneWidget);

      final context = tester.element(find.byType(ProfileSetupScreen));

      expect(Theme.of(context).brightness, Brightness.dark);

      expect(tester.takeException(), isNull);
    });

    // ======================================
    // TEST 14
    // ======================================

    testWidgets('Disables profile creation after successful submission', (
      tester,
    ) async {
      await launchScreen(tester);

      await submitProfile(tester, 'Sentry User');

      final button = tester.widget<FilledButton>(find.byKey(submitButtonKey));

      expect(button.onPressed, isNull);

      final field = tester.widget<TextFormField>(find.byKey(nameFieldKey));

      expect(field.enabled, isFalse);

      expect(profileService.creationRequests, 1);
    });
  });
}
