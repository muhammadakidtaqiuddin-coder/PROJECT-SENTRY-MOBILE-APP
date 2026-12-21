import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/profile_result.dart';

import 'package:project_sentry_mobile_app/screens/auth/auth_session_screen.dart';

import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';

import 'package:project_sentry_mobile_app/screens/profile/user_profile_screen.dart';

import 'package:project_sentry_mobile_app/screens/profile/edit_profile_screen.dart';

import 'helpers/profile_test_helper.dart';

void main() {
  late ProfileTestEnvironment environment;

  setUp(() {
    environment = ProfileTestEnvironment();
  });

  group('Profile editing integration', () {
    // ======================================
    // PE01
    // ======================================

    testWidgets('Updated profile propagates to authenticated screen', (
      tester,
    ) async {
      await environment.launch(tester);

      await environment.openEditor(tester);

      await environment.enterDisplayName(tester, 'Integrated User');

      await environment.tapButton(tester, editSaveKey);

      expect(find.byType(UserProfileScreen), findsOneWidget);

      final profileName = tester.widget<Text>(find.byKey(profileNameKey));

      expect(profileName.data, 'Integrated User');

      await tester.pageBack();

      await tester.pumpAndSettle();

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      final authenticatedName = tester.widget<Text>(
        find.byKey(const Key('authenticated_profile_name')),
      );

      expect(authenticatedName.data, 'Integrated User');
    });

    // ======================================
    // PE02
    // ======================================

    testWidgets('Updated profile is retrieved after logout and login', (
      tester,
    ) async {
      await environment.launch(tester);

      await environment.openEditor(tester);

      await environment.enterDisplayName(tester, 'Persisted User');

      await environment.tapButton(tester, editSaveKey);

      await environment.authenticate(tester, null);

      expect(find.byType(LoginScreen), findsOneWidget);

      await environment.authenticate(tester, profileTestUser);

      await environment.openProfile(tester);

      final name = tester.widget<Text>(find.byKey(profileNameKey));

      expect(name.data, 'Persisted User');
    });

    // ======================================
    // PE03
    // ======================================

    testWidgets('Account switching removes previous profile editor', (
      tester,
    ) async {
      await environment.seedProfile(
        uid: secondProfileTestUid,
        displayName: 'Second Account',
      );

      await environment.launch(tester);

      await environment.openEditor(tester);

      await environment.enterDisplayName(tester, 'Private Unsaved Name');

      await environment.authenticate(tester, secondProfileTestUser);

      expect(find.byType(EditProfileScreen), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.text('Private Unsaved Name'), findsNothing);

      expect(
        environment.readController(tester).profile?.uid,
        secondProfileTestUid,
      );

      expect(environment.profileService.updateRequests, 0);

      await environment.openProfile(tester);

      final name = tester.widget<Text>(find.byKey(profileNameKey));

      expect(name.data, 'Second Account');
    });

    // ======================================
    // PE04
    // ======================================

    testWidgets('Permission failure prevents further profile editing', (
      tester,
    ) async {
      await environment.launch(tester);

      await environment.openEditor(tester);

      environment.profileService.forcedUpdateResult =
          const ProfileResult.failure(
            code: 'permission-denied',
            description: 'Profile access denied.',
          );

      await environment.enterDisplayName(tester, 'Rejected Update');

      await environment.tapButton(tester, editSaveKey);

      final controller = environment.readController(tester);

      expect(controller.hasProfile, isFalse);

      expect(controller.profile, isNull);

      expect(find.byKey(editNameKey), findsNothing);

      expect(find.byKey(editSaveKey), findsNothing);

      expect(find.text('Rejected Update'), findsNothing);
    });

    // ======================================
    // PE05
    // ======================================

    testWidgets('Pending update cannot overwrite switched account', (
      tester,
    ) async {
      await environment.seedProfile(
        uid: secondProfileTestUid,
        displayName: 'Second Account',
      );

      await environment.launch(tester);

      await environment.openEditor(tester);

      final pending = Completer<void>();

      environment.profileService.pendingUpdate = pending;

      await environment.enterDisplayName(
        tester,
        'Delayed First Account Update',
      );

      await environment.tapButton(tester, editSaveKey, settle: false);

      expect(environment.profileService.updateRequests, 1);

      await environment.authenticate(tester, secondProfileTestUser);

      await tester.runAsync(() async {
        environment.profileService.pendingUpdate = null;

        pending.complete();

        await Future<void>.delayed(Duration.zero);
      });

      await tester.pumpAndSettle();

      final controller = environment.readController(tester);

      expect(controller.activeUid, secondProfileTestUid);

      expect(controller.profile?.uid, secondProfileTestUid);

      expect(controller.profile?.displayName, 'Second Account');

      expect(find.byType(EditProfileScreen), findsNothing);

      expect(find.text('Delayed First Account Update'), findsNothing);

      final storedProfile = await environment.profileService.getProfile();

      expect(storedProfile.profile?.displayName, 'Second Account');
    });
  });
}
