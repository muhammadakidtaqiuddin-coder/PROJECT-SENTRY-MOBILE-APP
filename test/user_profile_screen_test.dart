import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/screens/profile/user_profile_screen.dart';

import 'package:project_sentry_mobile_app/screens/profile/edit_profile_screen.dart';

import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';

import 'helpers/profile_test_helper.dart';

void main() {
  late ProfileTestEnvironment environment;

  setUp(() {
    environment = ProfileTestEnvironment();
  });

  group('User profile screen', () {
    // ======================================
    // UP01
    // ======================================

    testWidgets('Displays profile interface', (tester) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      expect(find.byType(UserProfileScreen), findsOneWidget);

      expect(find.text('My Profile'), findsOneWidget);

      expect(find.byKey(profileEditKey), findsOneWidget);

      expect(find.byKey(profileRefreshKey), findsOneWidget);
    });

    // ======================================
    // UP02
    // ======================================

    testWidgets('Displays stored Firestore display name', (tester) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      final name = tester.widget<Text>(find.byKey(profileNameKey));

      expect(name.data, originalDisplayName);
    });

    // ======================================
    // UP03
    // ======================================

    testWidgets('Displays authentication email address', (tester) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      final email = tester.widget<Text>(find.byKey(profileEmailKey));

      expect(email.data, profileTestUser.email);
    });

    // ======================================
    // UP04
    // ======================================

    testWidgets('Displays profile creation date', (tester) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      final profile = environment.readController(tester).profile!;

      final date = tester.widget<Text>(find.byKey(profileCreatedAtKey));

      expect(date.data, isNotEmpty);

      expect(date.data, contains(profile.createdAt.toLocal().year.toString()));
    });

    // ======================================
    // UP05
    // ======================================

    testWidgets('Edit button opens profile editor', (tester) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      await environment.tapButton(tester, profileEditKey);

      expect(find.byType(EditProfileScreen), findsOneWidget);
    });

    // ======================================
    // UP06
    // ======================================

    testWidgets('Refresh retrieves current profile', (tester) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      final previousRequests = environment.profileService.retrievalRequests;

      final refresh = find.byKey(profileRefreshKey);

      await tester.ensureVisible(refresh);

      await tester.runAsync(() async {
        final button = tester.widget<OutlinedButton>(
          find.descendant(of: refresh, matching: find.byType(OutlinedButton)),
        );

        button.onPressed!();

        await Future<void>.delayed(Duration.zero);
      });

      await tester.pumpAndSettle();

      expect(
        environment.profileService.retrievalRequests,
        previousRequests + 1,
      );

      expect(find.byKey(profileNameKey), findsOneWidget);
    });

    // ======================================
    // UP07
    // ======================================

    testWidgets('Profile reflects external display name updates', (
      tester,
    ) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      await tester.runAsync(() async {
        await environment.profileService.simulateExternalUpdate(
          displayName: 'Externally Updated User',
        );

        await Future<void>.delayed(Duration.zero);
      });

      await tester.pumpAndSettle();

      final name = tester.widget<Text>(find.byKey(profileNameKey));

      expect(name.data, 'Externally Updated User');
    });

    // ======================================
    // UP08
    // ======================================

    testWidgets('Failed refresh displays recovery interface', (tester) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      environment.profileService.simulateNetworkFailure = true;

      await environment.refreshProfile(tester);

      expect(find.text('Profile unavailable'), findsOneWidget);

      expect(find.byKey(profileRecoveryKey), findsOneWidget);

      expect(find.byKey(profileNameKey), findsNothing);
    });

    // ======================================
    // UP09
    // ======================================

    testWidgets('Recovery restores profile after network failure', (
      tester,
    ) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      environment.profileService.simulateNetworkFailure = true;

      await environment.refreshProfile(tester);

      expect(find.byKey(profileRecoveryKey), findsOneWidget);

      environment.profileService.simulateNetworkFailure = false;

      await environment.tapButton(tester, profileRecoveryKey);

      expect(find.byKey(profileNameKey), findsOneWidget);

      expect(find.byKey(profileRecoveryKey), findsNothing);
    });

    // ======================================
    // UP10
    // ======================================

    testWidgets('Logout removes previously displayed profile', (tester) async {
      await environment.launch(tester);

      await environment.openProfile(tester);

      await environment.authenticate(tester, null);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(UserProfileScreen), findsNothing);

      expect(find.text(originalDisplayName), findsNothing);
    });
  });
}
