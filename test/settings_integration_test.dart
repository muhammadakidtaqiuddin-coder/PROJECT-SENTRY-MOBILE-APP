import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/theme/app_theme.dart';

import 'package:project_sentry_mobile_app/models/risk_level.dart';
import 'package:project_sentry_mobile_app/models/simulation_scenario.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

import 'package:project_sentry_mobile_app/providers/preferences_controller.dart';

import 'package:project_sentry_mobile_app/screens/chats/chat_screen.dart';
import 'package:project_sentry_mobile_app/screens/settings/settings_detail_screens.dart';
import 'package:project_sentry_mobile_app/screens/settings/scenario_picker_screen.dart';

import 'package:project_sentry_mobile_app/widgets/security/risk_status_indicator.dart';

// ==========================================
// TEST APPLICATION
// ==========================================

Future<void> launchIntegrationApp(
  WidgetTester tester,
  PreferencesController preferences,
) async {
  await tester.pumpWidget(
    PreferencesScope(
      controller: preferences,

      child: ListenableBuilder(
        listenable: preferences,

        builder: (context, child) {
          return MaterialApp(
            theme: AppTheme.light,

            darkTheme: AppTheme.dark,

            themeMode: preferences.themeMode,

            home: const MainNavigation(),

            routes: AppRoutes.routes,
          );
        },
      ),
    ),
  );

  await tester.pumpAndSettle();
}

// ==========================================
// NAVIGATION HELPERS
// ==========================================

Future<void> selectTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(NavigationBar),

    matching: find.text(label),
  );

  await tester.tap(tab);

  await tester.pumpAndSettle();
}

Finder scrollableInside(Finder container) {
  return find.descendant(of: container, matching: find.byType(Scrollable));
}

// ==========================================
// SCROLL POSITION RESET
// ==========================================

Future<void> resetScrollPosition(WidgetTester tester, Finder scrollable) async {
  expect(
    scrollable,
    findsOneWidget,
    reason: 'Expected exactly one scrollable widget.',
  );

  final scrollableState = tester.state<ScrollableState>(scrollable);

  final position = scrollableState.position;

  position.jumpTo(position.minScrollExtent);

  await tester.pumpAndSettle();
}

// ==========================================
// SAFE SCROLLING AND TAP HELPER
// ==========================================

Future<void> tapVisible(
  WidgetTester tester,
  Finder target, {
  required Finder scrollable,
}) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 150, scrollable: scrollable);

    await tester.pumpAndSettle();
  }

  expect(target, findsOneWidget, reason: 'The requested target must exist.');

  // Centre the target within the viewport.
  await Scrollable.ensureVisible(
    tester.element(target),

    alignment: 0.5,

    duration: Duration.zero,

    alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
  );

  await tester.pumpAndSettle();

  // Ensure the target can receive pointer events.
  expect(
    target.hitTestable(),

    findsOneWidget,

    reason: 'The target must be visible and tappable.',
  );

  await tester.tap(target.hitTestable());

  await tester.pumpAndSettle();
}

// ==========================================
// SETTINGS NAVIGATION
// ==========================================

Future<void> openSettingsCategory(WidgetTester tester, String tileKey) async {
  await selectTab(tester, 'Settings');

  final settingsList = find.byKey(const Key('settings_list'));

  final scrollable = scrollableInside(settingsList);

  // FIX:
  // Settings retains its scroll position after
  // returning from another screen.
  //
  // Reset to the top before searching for
  // a settings category.

  await resetScrollPosition(tester, scrollable);

  await tapVisible(tester, find.byKey(Key(tileKey)), scrollable: scrollable);
}

// ==========================================
// SCENARIO PICKER NAVIGATION
// ==========================================

Future<void> openScenarioPicker(WidgetTester tester) async {
  await openSettingsCategory(tester, 'developer_options_tile');

  await tapVisible(
    tester,

    find.byKey(const Key('open_scenario_picker')),

    scrollable: find.byType(Scrollable),
  );

  expect(find.byType(ScenarioPickerScreen), findsOneWidget);
}

Finder scenarioScrollable() {
  return scrollableInside(find.byKey(const Key('scenario_picker_list')));
}

// ==========================================
// SCENARIO HELPERS
// ==========================================

Future<void> applyScenario(
  WidgetTester tester,
  SimulationScenario scenario,
) async {
  // Aisyah Rahman is the first contact
  // in the alphabetically sorted mock dataset.

  // Start from the top so this helper also works
  // when applying multiple scenarios.
  await resetScrollPosition(tester, scenarioScrollable());

  await tapVisible(
    tester,

    find.byKey(ValueKey('scenario_${scenario.name}')),

    scrollable: scenarioScrollable(),
  );

  await tapVisible(
    tester,

    find.byKey(const Key('apply_simulation_button')),

    scrollable: scenarioScrollable(),
  );
}

Future<void> returnFromScenarioPicker(WidgetTester tester) async {
  // Return from Scenario Picker
  // to Developer Options.
  await tester.pageBack();

  await tester.pumpAndSettle();

  // Return from Developer Options
  // to the main Settings screen.
  await tester.pageBack();

  await tester.pumpAndSettle();
}

// ==========================================
// CHAT HELPERS
// ==========================================

Finder conversationTile(String conversationId) {
  return find.byKey(ValueKey(conversationId));
}

Future<void> openConversation(
  WidgetTester tester,
  String conversationId,
) async {
  await selectTab(tester, 'Chats');

  final scrollable = scrollableInside(
    find.byKey(const PageStorageKey('conversation_list')),
  );

  // Ensure conversation searches begin
  // from a predictable scroll position.
  await resetScrollPosition(tester, scrollable);

  await tapVisible(
    tester,

    conversationTile(conversationId),

    scrollable: scrollable,
  );

  expect(find.byType(ChatScreen), findsOneWidget);
}

// ==========================================
// LOGOUT HELPER
// ==========================================

Future<void> logout(WidgetTester tester) async {
  await selectTab(tester, 'Settings');

  final scrollable = scrollableInside(find.byKey(const Key('settings_list')));

  await resetScrollPosition(tester, scrollable);

  await tapVisible(tester, find.text('Log Out'), scrollable: scrollable);

  expect(find.text('Log out?'), findsOneWidget);

  final confirmButton = find.descendant(
    of: find.byType(AlertDialog),

    matching: find.text('Log Out'),
  );

  await tester.tap(confirmButton);

  await tester.pumpAndSettle();
}

// ==========================================
// LOGIN HELPER
// ==========================================

Future<void> loginAgain(WidgetTester tester) async {
  final fields = find.byType(TextField);

  expect(fields, findsAtLeastNWidgets(2));

  await tester.enterText(fields.at(0), 'demo@example.com');

  await tester.enterText(fields.at(1), 'Sample123');

  final signIn = find.text('Sign In');

  await tester.ensureVisible(signIn);

  await tester.pumpAndSettle();

  await tester.tap(signIn);

  // Allow the existing mock login delay
  // to complete.
  await tester.pump(const Duration(seconds: 1));

  await tester.pumpAndSettle();

  expect(find.byType(MainNavigation), findsOneWidget);
}

// ==========================================
// INTEGRATION TEST SUITE
// ==========================================

void main() {
  late PreferencesController preferences;

  setUp(() {
    preferences = PreferencesController();
  });

  tearDown(() {
    preferences.dispose();
  });

  final warningBanner = find.byKey(const Key('security_warning_banner'));

  group('Settings integration', () {
    // ======================================
    // TEST 01
    // DARK THEME PERSISTS IN CHATS
    // ======================================

    testWidgets('Dark theme remains active in Chats', (tester) async {
      await launchIntegrationApp(tester, preferences);

      await openSettingsCategory(tester, 'appearance_settings_tile');

      await tapVisible(
        tester,

        find.byKey(const ValueKey('theme_option_dark')),

        scrollable: scrollableInside(
          find.byKey(const Key('appearance_settings_list')),
        ),
      );

      expect(preferences.themeMode, ThemeMode.dark);

      await tester.pageBack();

      await tester.pumpAndSettle();

      await openConversation(tester, 'conv_001');

      final chatContext = tester.element(find.byType(ChatScreen));

      expect(Theme.of(chatContext).brightness, Brightness.dark);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // ======================================
    // TEST 02
    // THEME SURVIVES LOGOUT
    // ======================================

    testWidgets('Selected theme survives logout', (tester) async {
      preferences.setThemeMode(ThemeMode.dark);

      await launchIntegrationApp(tester, preferences);

      await logout(tester);

      expect(find.text('Sign In'), findsOneWidget);

      expect(preferences.themeMode, ThemeMode.dark);

      final loginContext = tester.element(find.text('Sign In'));

      expect(Theme.of(loginContext).brightness, Brightness.dark);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // ======================================
    // TEST 03
    // NOTIFICATIONS AND SECURITY INDEPENDENCE
    // ======================================

    testWidgets('Disabling notifications preserves security warnings', (
      tester,
    ) async {
      await launchIntegrationApp(tester, preferences);

      await openSettingsCategory(tester, 'notification_settings_tile');

      await tapVisible(
        tester,

        find.byKey(const Key('message_notifications_switch')),

        scrollable: find.byType(Scrollable),
      );

      expect(preferences.messageNotifications, isFalse);

      await tester.pageBack();

      await tester.pumpAndSettle();

      await openConversation(tester, 'conv_003');

      expect(warningBanner, findsOneWidget);

      expect(find.text('HIGH — Potential account compromise'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // ======================================
    // TEST 04
    // SCENARIO UPDATES RISK INDICATOR
    // ======================================

    testWidgets('Scenario changes conversation risk indicator', (tester) async {
      await launchIntegrationApp(tester, preferences);

      await openScenarioPicker(tester);

      await applyScenario(tester, SimulationScenario.combinedAnomalies);

      await returnFromScenarioPicker(tester);

      await selectTab(tester, 'Chats');

      final scrollable = scrollableInside(
        find.byKey(const PageStorageKey('conversation_list')),
      );

      await resetScrollPosition(tester, scrollable);

      final tile = conversationTile('conv_001');

      final indicatorFinder = find.descendant(
        of: tile,

        matching: find.byType(RiskStatusIndicator),
      );

      expect(indicatorFinder, findsOneWidget);

      final indicator = tester.widget<RiskStatusIndicator>(indicatorFinder);

      expect(indicator.level, RiskLevel.high);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // ======================================
    // TEST 05
    // SCENARIO UPDATES WARNING BANNER
    // ======================================

    testWidgets('Scenario changes recipient warning banner', (tester) async {
      await launchIntegrationApp(tester, preferences);

      await openScenarioPicker(tester);

      await applyScenario(tester, SimulationScenario.loginAnomaly);

      await returnFromScenarioPicker(tester);

      await openConversation(tester, 'conv_001');

      expect(warningBanner, findsOneWidget);

      expect(find.text('MEDIUM — Unusual activity'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // ======================================
    // TEST 06
    // SECURITY OVERVIEW SYNCHRONIZATION
    // CORRECTED SCROLL NAVIGATION
    // ======================================

    testWidgets('Security overview reflects applied scenario', (tester) async {
      await launchIntegrationApp(tester, preferences);

      await openScenarioPicker(tester);

      await applyScenario(tester, SimulationScenario.combinedAnomalies);

      await returnFromScenarioPicker(tester);

      // The updated openSettingsCategory()
      // automatically resets the Settings
      // scroll position before navigation.

      await openSettingsCategory(tester, 'security_settings_tile');

      expect(find.byType(SecuritySettingsScreen), findsOneWidget);

      expect(find.text('Flagged accounts: 3'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // ======================================
    // TEST 07
    // RESET ORIGINAL MOCK ASSESSMENTS
    // ======================================

    testWidgets('Reset simulation restores original warnings', (tester) async {
      await launchIntegrationApp(tester, preferences);

      await openScenarioPicker(tester);

      await applyScenario(tester, SimulationScenario.combinedAnomalies);

      await tapVisible(
        tester,

        find.byKey(const Key('reset_simulation_button')),

        scrollable: scenarioScrollable(),
      );

      expect(find.text('Reset simulations?'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),

          matching: find.text('Reset'),
        ),
      );

      await tester.pumpAndSettle();

      await returnFromScenarioPicker(tester);

      // Aisyah returns to LOW risk.
      await openConversation(tester, 'conv_001');

      expect(warningBanner, findsNothing);

      await tester.pageBack();

      await tester.pumpAndSettle();

      // Farah retains the original HIGH
      // mock risk assessment.
      await openConversation(tester, 'conv_003');

      expect(warningBanner, findsOneWidget);

      expect(find.text('HIGH — Potential account compromise'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // ======================================
    // TEST 08
    // SESSION AND PREFERENCES LIFECYCLE
    // ======================================

    testWidgets('Logout resets simulations but retains preferences', (
      tester,
    ) async {
      preferences.setThemeMode(ThemeMode.dark);

      preferences.setMessageNotifications(false);

      await launchIntegrationApp(tester, preferences);

      await openScenarioPicker(tester);

      await applyScenario(tester, SimulationScenario.combinedAnomalies);

      await returnFromScenarioPicker(tester);

      await logout(tester);

      await loginAgain(tester);

      // Application-wide preferences
      // should survive session termination.

      expect(preferences.themeMode, ThemeMode.dark);

      expect(preferences.messageNotifications, isFalse);

      await openConversation(tester, 'conv_001');

      // The new authenticated mock session
      // restores Aisyah's original LOW risk.

      expect(warningBanner, findsNothing);

      final chatContext = tester.element(find.byType(ChatScreen));

      expect(Theme.of(chatContext).brightness, Brightness.dark);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
