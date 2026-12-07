import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/constants/app_constants.dart';

import 'package:project_sentry_mobile_app/models/risk_level.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

import 'package:project_sentry_mobile_app/providers/messaging_controller.dart';
import 'package:project_sentry_mobile_app/providers/security_controller.dart';

import 'package:project_sentry_mobile_app/screens/settings/settings_detail_screens.dart';
import 'package:project_sentry_mobile_app/screens/security/risk_details_screen.dart';

import 'package:project_sentry_mobile_app/widgets/security/risk_status_indicator.dart';

// ==========================================
// TEST HELPERS
// ==========================================

Future<void> launchSettingsApp(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(home: const MainNavigation(), routes: AppRoutes.routes),
  );

  await tester.pumpAndSettle();

  final settingsTab = find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text('Settings'),
  );

  await tester.tap(settingsTab);

  await tester.pumpAndSettle();
}

Future<void> openSettingsCategory(WidgetTester tester, String key) async {
  final tile = find.byKey(Key(key));

  await tester.scrollUntilVisible(
    tile,
    200,

    scrollable: find.descendant(
      of: find.byKey(const Key('settings_list')),

      matching: find.byType(Scrollable),
    ),
  );

  await tester.pumpAndSettle();

  await tester.tap(tile);

  await tester.pumpAndSettle();
}

Future<void> launchSecurityOverview(
  WidgetTester tester, {
  required MessagingController messaging,
  required SecurityController security,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: SecuritySettingsScreen(
        messagingController: messaging,
        securityController: security,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

// ==========================================
// SETTINGS NAVIGATION TESTS
// ==========================================

void main() {
  group('Settings navigation', () {
    // TEST 01
    testWidgets('Account settings displays current user', (tester) async {
      await launchSettingsApp(tester);

      await openSettingsCategory(tester, 'account_settings_tile');

      expect(find.byType(AccountSettingsScreen), findsOneWidget);

      expect(find.text('Demo User'), findsWidgets);

      expect(find.text('demo@example.com'), findsOneWidget);
    });

    // TEST 02
    testWidgets('Security settings opens risk overview', (tester) async {
      await launchSettingsApp(tester);

      await openSettingsCategory(tester, 'security_settings_tile');

      expect(find.byType(SecuritySettingsScreen), findsOneWidget);

      expect(find.text('SENTRY security overview'), findsOneWidget);

      expect(find.text('Flagged accounts: 2'), findsOneWidget);
    });

    // TEST 03
    testWidgets('Notifications screen opens', (tester) async {
      await launchSettingsApp(tester);

      await openSettingsCategory(tester, 'notification_settings_tile');

      expect(find.byType(NotificationSettingsScreen), findsOneWidget);

      expect(find.text('Message notifications'), findsOneWidget);
    });

    // TEST 04
    testWidgets('Privacy screen opens', (tester) async {
      await launchSettingsApp(tester);

      await openSettingsCategory(tester, 'privacy_settings_tile');

      expect(find.byType(PrivacySettingsScreen), findsOneWidget);

      expect(find.text('Privacy-preserving detection'), findsOneWidget);

      expect(find.text('Message content'), findsOneWidget);
    });

    // TEST 05
    testWidgets('Help and Support screen opens', (tester) async {
      await launchSettingsApp(tester);

      await openSettingsCategory(tester, 'help_settings_tile');

      expect(find.byType(HelpSupportScreen), findsOneWidget);

      expect(find.text('Security guidance'), findsOneWidget);
    });

    // TEST 06
    testWidgets('About screen displays application version', (tester) async {
      await launchSettingsApp(tester);

      await openSettingsCategory(tester, 'about_settings_tile');

      expect(find.byType(AboutSettingsScreen), findsOneWidget);

      expect(find.text(AppConstants.appName), findsOneWidget);

      expect(find.text('Version ${AppConstants.appVersion}'), findsOneWidget);
    });
  });

  // ==========================================
  // ACCOUNT AND HELP TESTS
  // ==========================================

  group('Settings information', () {
    // TEST 07
    testWidgets('Account handles unregistered phone number', (tester) async {
      final messaging = MessagingController();

      addTearDown(messaging.dispose);

      await tester.pumpWidget(
        MaterialApp(home: AccountSettingsScreen(user: messaging.currentUser)),
      );

      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Not registered'),
        150,
        scrollable: find.byType(Scrollable),
      );

      expect(find.text('Not registered'), findsOneWidget);
    });

    // TEST 08
    testWidgets('Help question expands security guidance', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: HelpSupportScreen()));

      await tester.pumpAndSettle();

      final question = find.text('What does HIGH risk mean?');

      await tester.scrollUntilVisible(
        question,
        150,
        scrollable: find.byType(Scrollable),
      );

      await tester.tap(question);

      await tester.pumpAndSettle();

      expect(
        find.text(
          'The assessed account may be compromised. '
          'Verify the sender independently before '
          'sharing sensitive information or acting '
          'on unexpected requests.',
        ),
        findsOneWidget,
      );
    });
  });

  // ==========================================
  // LIVE SECURITY OVERVIEW TESTS
  // ==========================================

  group('Security overview', () {
    late MessagingController messaging;
    late SecurityController security;

    setUp(() {
      messaging = MessagingController();
      security = SecurityController();
    });

    tearDown(() {
      messaging.dispose();
      security.dispose();
    });

    // TEST 09
    testWidgets('Overview reacts to risk assessment changes', (tester) async {
      await launchSecurityOverview(
        tester,
        messaging: messaging,
        security: security,
      );

      expect(find.text('Flagged accounts: 2'), findsOneWidget);

      security.simulateRisk(userId: 'user_002', level: RiskLevel.high);

      await tester.pumpAndSettle();

      expect(find.text('Flagged accounts: 3'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 10
    testWidgets('Contact risk indicator reflects controller', (tester) async {
      await launchSecurityOverview(
        tester,
        messaging: messaging,
        security: security,
      );

      final tile = find.byKey(const ValueKey('security_contact_user_002'));

      await tester.scrollUntilVisible(
        tile,
        150,
        scrollable: find.byType(Scrollable),
      );

      security.simulateRisk(userId: 'user_002', level: RiskLevel.high);

      await tester.pumpAndSettle();

      final indicator = tester.widget<RiskStatusIndicator>(
        find.descendant(of: tile, matching: find.byType(RiskStatusIndicator)),
      );

      expect(indicator.level, RiskLevel.high);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 11
    testWidgets('Contact assessment opens risk details', (tester) async {
      await launchSecurityOverview(
        tester,
        messaging: messaging,
        security: security,
      );

      final tile = find.byKey(const ValueKey('security_contact_user_004'));

      // Scroll until the contact widget is built.
      await tester.scrollUntilVisible(
        tile,
        150,
        scrollable: find.byType(Scrollable),
      );

      await tester.pumpAndSettle();

      // Ensure the actual tile is visible.
      await tester.ensureVisible(tile);

      await tester.pumpAndSettle();

      // Move the tile further into the viewport
      // if its centre is still outside the screen.
      if (tile.hitTestable().evaluate().isEmpty) {
        await tester.drag(find.byType(Scrollable), const Offset(0, -200));

        await tester.pumpAndSettle();
      }

      // Verify that the tile can receive a tap.
      expect(tile.hitTestable(), findsOneWidget);

      await tester.tap(tile.hitTestable());

      await tester.pumpAndSettle();

      expect(find.byType(RiskDetailsScreen), findsOneWidget);

      final details = tester.widget<RiskDetailsScreen>(
        find.byType(RiskDetailsScreen),
      );

      expect(details.assessment.userId, 'user_004');

      expect(details.assessment.level, RiskLevel.high);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 12
    testWidgets('Missing assessment remains unassessed', (tester) async {
      security.clearAssessment('user_002');

      await launchSecurityOverview(
        tester,
        messaging: messaging,
        security: security,
      );

      final tile = find.byKey(const ValueKey('security_contact_user_002'));

      await tester.scrollUntilVisible(
        tile,
        150,
        scrollable: find.byType(Scrollable),
      );

      expect(
        find.descendant(of: tile, matching: find.text('UNASSESSED')),
        findsOneWidget,
      );

      expect(
        find.descendant(of: tile, matching: find.text('LOW')),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
