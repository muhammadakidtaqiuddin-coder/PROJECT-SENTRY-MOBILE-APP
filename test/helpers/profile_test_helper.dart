import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/main.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';
import 'package:project_sentry_mobile_app/models/profile_result.dart';

import 'package:project_sentry_mobile_app/providers/user_profile_controller.dart';
import 'package:project_sentry_mobile_app/providers/user_profile_scope.dart';

import 'package:project_sentry_mobile_app/navigation/auth_gate.dart';

import '../auth_controller_test.dart' show FakeAuthService;

import '../user_profile_service_test.dart' show FakeUserProfileService;

// ==========================================
// TEST ACCOUNTS
// ==========================================

const profileTestUid = 'test_user_001';

const secondProfileTestUid = 'test_user_002';

const originalDisplayName = 'Original User';

const profileTestUser = AuthUser(
  uid: profileTestUid,
  email: 'profile@example.com',
);

const secondProfileTestUser = AuthUser(
  uid: secondProfileTestUid,
  email: 'second@example.com',
);

// ==========================================
// WIDGET KEYS
// ==========================================

const viewProfileKey = Key('authenticated_view_profile_button');

const profileNameKey = Key('user_profile_display_name');

const profileEmailKey = Key('user_profile_email_value');

const profileCreatedAtKey = Key('user_profile_created_at');

const profileEditKey = Key('user_profile_edit_button');

const profileRefreshKey = Key('user_profile_refresh_button');

const profileRecoveryKey = Key('user_profile_recovery_button');

const editNameKey = Key('edit_profile_display_name');

const editEmailKey = Key('edit_profile_email_value');

const editSaveKey = Key('edit_profile_save_button');

const editCancelKey = Key('edit_profile_cancel_button');

const editErrorKey = Key('edit_profile_error_message');

// ==========================================
// EXTENDED FAKE PROFILE SERVICE
// ==========================================

class ProfileEditingTestService extends FakeUserProfileService {
  int retrievalRequests = 0;

  int updateRequests = 0;

  String? submittedDisplayName;

  Completer<void>? pendingUpdate;

  ProfileResult? forcedUpdateResult;

  @override
  Future<ProfileResult> getProfile() async {
    retrievalRequests++;

    return super.getProfile();
  }

  @override
  Future<ProfileResult> updateProfile({required String displayName}) async {
    updateRequests++;

    submittedDisplayName = displayName;

    final requestUid = currentUid;

    final pending = pendingUpdate;

    if (pending != null) {
      await pending.future;
    }

    if (currentUid != requestUid) {
      return const ProfileResult.failure(
        code: 'session-changed',
        description: 'Your session has changed.',
      );
    }

    final forcedResult = forcedUpdateResult;

    if (forcedResult != null) {
      return forcedResult;
    }

    return super.updateProfile(displayName: displayName);
  }

  Future<ProfileResult> simulateExternalUpdate({required String displayName}) {
    return super.updateProfile(displayName: displayName);
  }
}

// ==========================================
// SHARED TEST ENVIRONMENT
// ==========================================

class ProfileTestEnvironment {
  final authService = FakeAuthService();

  final profileService = ProfileEditingTestService();

  // ========================================
  // PROFILE SEEDING
  // ========================================

  Future<void> seedProfile({
    String uid = profileTestUid,
    String displayName = originalDisplayName,
  }) async {
    final previousUid = profileService.currentUid;

    profileService.currentUid = uid;

    final result = await profileService.createProfile(displayName: displayName);

    expect(result.isSuccess, isTrue);

    profileService.currentUid = previousUid;
  }

  // ========================================
  // APPLICATION INITIALISATION
  // ========================================

  Future<void> launch(WidgetTester tester, {bool createProfile = true}) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.pump();

      await authService.dispose();

      await profileService.dispose();
    });

    if (createProfile) {
      await seedProfile();
    }

    await tester.pumpWidget(
      MyApp(authService: authService, profileService: profileService),
    );

    await tester.pump();

    await authenticate(tester, profileTestUser);
  }

  // ========================================
  // AUTHENTICATION
  // ========================================

  Future<void> authenticate(WidgetTester tester, AuthUser? user) async {
    await tester.runAsync(() async {
      profileService.currentUid = user?.uid;

      authService.emitUser(user);

      await Future<void>.delayed(Duration.zero);
    });

    await tester.pump();

    await tester.pumpAndSettle();
  }

  // ========================================
  // PROFILE CONTROLLER
  // ========================================

  UserProfileController readController(WidgetTester tester) {
    final context = tester.element(
      find.byType(AuthGate, skipOffstage: false).first,
    );

    return UserProfileScope.read(context);
  }

  // ========================================
  // BUTTON INTERACTION
  // ========================================

  Future<void> tapButton(
    WidgetTester tester,
    Key key, {
    bool settle = true,
  }) async {
    final finder = find.byKey(key);

    await tester.ensureVisible(finder);

    await tester.tap(finder);

    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  // ========================================
  // PROFILE NAVIGATION
  // ========================================

  Future<void> openProfile(WidgetTester tester) async {
    await tapButton(tester, viewProfileKey);
  }

  Future<void> openEditor(WidgetTester tester) async {
    await openProfile(tester);

    await tapButton(tester, profileEditKey);
  }

  // ========================================
  // DISPLAY NAME INPUT
  // ========================================

  Future<void> enterDisplayName(WidgetTester tester, String value) async {
    final field = find.descendant(
      of: find.byKey(editNameKey),
      matching: find.byType(TextFormField),
    );

    await tester.enterText(field, value);

    await tester.pump();
  }

  // ========================================
  // BUTTON STATE
  // ========================================

  FilledButton readFilledButton(WidgetTester tester, Key key) {
    return tester.widget<FilledButton>(
      find.descendant(of: find.byKey(key), matching: find.byType(FilledButton)),
    );
  }

  // ========================================
  // ASYNCHRONOUS REFRESH
  // ========================================

  Future<void> refreshProfile(WidgetTester tester) async {
    final controller = readController(tester);

    await tester.runAsync(() async {
      await controller.refreshProfile();
    });

    await tester.pumpAndSettle();
  }
}
