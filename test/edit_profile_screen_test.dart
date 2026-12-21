import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/screens/profile/edit_profile_screen.dart';

import 'package:project_sentry_mobile_app/screens/profile/user_profile_screen.dart';

import 'helpers/profile_test_helper.dart';

void main() {
  late ProfileTestEnvironment environment;

  setUp(() {
    environment = ProfileTestEnvironment();
  });

  Future<void> launchEditor(WidgetTester tester) async {
    await environment.launch(tester);

    await environment.openEditor(tester);
  }

  Future<void> saveName(WidgetTester tester, String name) async {
    await environment.enterDisplayName(tester, name);

    await environment.tapButton(tester, editSaveKey);
  }

  group('Edit profile screen', () {
    // ======================================
    // EP01
    // ======================================

    testWidgets('Displays profile editing interface', (tester) async {
      await launchEditor(tester);

      expect(find.byType(EditProfileScreen), findsOneWidget);

      expect(find.byKey(editNameKey), findsOneWidget);

      expect(find.byKey(editSaveKey), findsOneWidget);

      expect(find.byKey(editCancelKey), findsOneWidget);
    });

    // ======================================
    // EP02
    // ======================================

    testWidgets('Prefills existing display name', (tester) async {
      await launchEditor(tester);

      final field = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(editNameKey),
          matching: find.byType(TextFormField),
        ),
      );

      expect(field.controller?.text, originalDisplayName);
    });

    // ======================================
    // EP03
    // ======================================

    testWidgets('Email address is displayed without editable field', (
      tester,
    ) async {
      await launchEditor(tester);

      final email = tester.widget<Text>(find.byKey(editEmailKey));

      expect(email.data, profileTestUser.email);

      expect(find.byType(TextFormField), findsOneWidget);
    });

    // ======================================
    // EP04
    // ======================================

    testWidgets('Save remains disabled without changes', (tester) async {
      await launchEditor(tester);

      final button = environment.readFilledButton(tester, editSaveKey);

      expect(button.onPressed, isNull);

      expect(environment.profileService.updateRequests, 0);
    });

    // ======================================
    // EP05
    // ======================================

    testWidgets('Whitespace-only changes do not trigger update', (
      tester,
    ) async {
      await launchEditor(tester);

      await environment.enterDisplayName(tester, '  $originalDisplayName  ');

      final button = environment.readFilledButton(tester, editSaveKey);

      expect(button.onPressed, isNull);

      expect(environment.profileService.updateRequests, 0);
    });

    // ======================================
    // EP06
    // ======================================

    testWidgets('Rejects empty display name', (tester) async {
      await launchEditor(tester);

      await saveName(tester, '');

      expect(find.text('Please enter your display name.'), findsOneWidget);

      expect(environment.profileService.updateRequests, 0);
    });

    // ======================================
    // EP07
    // ======================================

    testWidgets('Rejects display name below minimum length', (tester) async {
      await launchEditor(tester);

      await saveName(tester, 'A');

      expect(
        find.text(
          'Display name must contain between '
          '2 and 50 characters.',
        ),
        findsOneWidget,
      );

      expect(environment.profileService.updateRequests, 0);
    });

    // ======================================
    // EP08
    // ======================================

    testWidgets('Rejects display name above maximum length', (tester) async {
      await launchEditor(tester);

      await saveName(tester, List.filled(51, 'A').join());

      expect(
        find.text(
          'Display name must contain between '
          '2 and 50 characters.',
        ),
        findsOneWidget,
      );

      expect(environment.profileService.updateRequests, 0);
    });

    // ======================================
    // EP09
    // ======================================

    testWidgets('Accepts valid display name modification', (tester) async {
      await launchEditor(tester);

      await saveName(tester, 'Updated Sentry User');

      expect(environment.profileService.updateRequests, 1);

      expect(
        environment.readController(tester).profile?.displayName,
        'Updated Sentry User',
      );

      expect(find.byType(UserProfileScreen), findsOneWidget);

      expect(find.byType(EditProfileScreen), findsNothing);
    });

    // ======================================
    // EP10
    // ======================================

    testWidgets('Trims display name before submitting update', (tester) async {
      await launchEditor(tester);

      await saveName(tester, '  Trimmed User  ');

      expect(environment.profileService.submittedDisplayName, 'Trimmed User');

      expect(
        environment.readController(tester).profile?.displayName,
        'Trimmed User',
      );
    });

    // ======================================
    // EP11
    // ======================================

    testWidgets('Update preserves UID and creation timestamp', (tester) async {
      await launchEditor(tester);

      final original = environment.readController(tester).profile!;

      await saveName(tester, 'Timestamp Test User');

      final updated = environment.readController(tester).profile!;

      expect(updated.uid, original.uid);

      expect(updated.createdAt, original.createdAt);

      expect(updated.updatedAt.isAfter(original.updatedAt), isTrue);
    });

    // ======================================
    // EP12
    // ======================================

    testWidgets('Failed update preserves original profile', (tester) async {
      await launchEditor(tester);

      environment.profileService.simulateNetworkFailure = true;

      await saveName(tester, 'Failed Update');

      expect(find.byType(EditProfileScreen), findsOneWidget);

      expect(find.byKey(editErrorKey), findsOneWidget);

      expect(
        environment.readController(tester).profile?.displayName,
        originalDisplayName,
      );
    });

    // ======================================
    // EP13
    // ======================================

    testWidgets('Failed update can be retried successfully', (tester) async {
      await launchEditor(tester);

      environment.profileService.simulateNetworkFailure = true;

      await saveName(tester, 'Recovered Update');

      expect(find.byKey(editErrorKey), findsOneWidget);

      environment.profileService.simulateNetworkFailure = false;

      await environment.tapButton(tester, editSaveKey);

      expect(environment.profileService.updateRequests, 2);

      expect(
        environment.readController(tester).profile?.displayName,
        'Recovered Update',
      );

      expect(find.byType(UserProfileScreen), findsOneWidget);
    });

    // ======================================
    // EP14
    // ======================================

    testWidgets('Pending update prevents duplicate submission', (tester) async {
      await launchEditor(tester);

      final pending = Completer<void>();

      environment.profileService.pendingUpdate = pending;

      await environment.enterDisplayName(tester, 'Pending Update');

      await environment.tapButton(tester, editSaveKey, settle: false);

      expect(environment.profileService.updateRequests, 1);

      expect(find.text('Saving...'), findsOneWidget);

      final button = environment.readFilledButton(tester, editSaveKey);

      expect(button.onPressed, isNull);

      final cancelButton = tester.widget<TextButton>(
        find.descendant(
          of: find.byKey(editCancelKey),
          matching: find.byType(TextButton),
        ),
      );

      expect(cancelButton.onPressed, isNull);

      await tester.tap(find.byKey(editSaveKey), warnIfMissed: false);

      await tester.pump();

      expect(environment.profileService.updateRequests, 1);

      environment.profileService.pendingUpdate = null;

      pending.complete();

      await tester.pumpAndSettle();

      expect(find.byType(UserProfileScreen), findsOneWidget);
    });

    // ======================================
    // EP15
    // ======================================

    testWidgets('Cancel discards unsaved display name', (tester) async {
      await launchEditor(tester);

      await environment.enterDisplayName(tester, 'Unsaved Name');

      await environment.tapButton(tester, editCancelKey);

      expect(find.byType(UserProfileScreen), findsOneWidget);

      expect(find.byType(EditProfileScreen), findsNothing);

      expect(environment.profileService.updateRequests, 0);

      expect(
        environment.readController(tester).profile?.displayName,
        originalDisplayName,
      );
    });
  });
}
