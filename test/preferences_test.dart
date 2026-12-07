import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/theme/app_theme.dart';

import 'package:project_sentry_mobile_app/providers/preferences_controller.dart';

import 'package:project_sentry_mobile_app/screens/settings/preference_screens.dart';
import 'package:project_sentry_mobile_app/screens/settings/settings_detail_screens.dart';

// ==========================================
// TEST APPLICATION
// ==========================================

Future<void> launchPreferencesApp(
  WidgetTester tester, {
  required PreferencesController controller,
  required Widget screen,
}) async {
  await tester.pumpWidget(
    PreferencesScope(
      controller: controller,

      child: ListenableBuilder(
        listenable: controller,

        builder: (context, child) {
          return MaterialApp(
            theme: AppTheme.light,

            darkTheme: AppTheme.dark,

            themeMode: controller.themeMode,

            home: screen,
          );
        },
      ),
    ),
  );

  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
  }

  await tester.ensureVisible(finder);

  await tester.pumpAndSettle();

  expect(finder.hitTestable(), findsOneWidget);

  await tester.tap(finder.hitTestable());

  await tester.pumpAndSettle();
}

void main() {
  // ========================================
  // PREFERENCES CONTROLLER
  // ========================================

  group('Preferences controller', () {
    late PreferencesController controller;

    setUp(() {
      controller = PreferencesController();
    });

    tearDown(() {
      controller.dispose();
    });

    // TEST 01
    test('Uses default preferences', () {
      expect(controller.themeMode, ThemeMode.system);

      expect(controller.messageNotifications, isTrue);

      expect(controller.notificationSounds, isTrue);
    });

    // TEST 02
    test('Changes theme to light', () {
      controller.setThemeMode(ThemeMode.light);

      expect(controller.themeMode, ThemeMode.light);

      expect(controller.themeLabel, 'Light');
    });

    // TEST 03
    test('Changes theme to dark', () {
      controller.setThemeMode(ThemeMode.dark);

      expect(controller.themeMode, ThemeMode.dark);

      expect(controller.themeLabel, 'Dark');
    });

    // TEST 04
    test('Restores system theme', () {
      controller.setThemeMode(ThemeMode.dark);

      controller.setThemeMode(ThemeMode.system);

      expect(controller.themeMode, ThemeMode.system);

      expect(controller.themeLabel, 'System');
    });

    // TEST 05
    test('Disables message notifications', () {
      controller.setMessageNotifications(false);

      expect(controller.messageNotifications, isFalse);
    });

    // TEST 06
    test('Updates notification sound preference', () {
      controller.setNotificationSounds(false);

      expect(controller.notificationSounds, isFalse);

      expect(controller.effectiveNotificationSounds, isFalse);
    });

    // TEST 07
    test('Disabling messages suppresses effective sounds', () {
      controller.setMessageNotifications(false);

      expect(controller.notificationSounds, isTrue);

      expect(controller.effectiveNotificationSounds, isFalse);
    });

    // TEST 08
    test('Re-enabling messages restores sound preference', () {
      controller.setMessageNotifications(false);

      controller.setMessageNotifications(true);

      expect(controller.effectiveNotificationSounds, isTrue);
    });

    // TEST 09
    test('Security warnings remain independent', () {
      controller.setMessageNotifications(false);

      controller.setNotificationSounds(false);

      expect(controller.securityWarningsEnabled, isTrue);
    });

    // TEST 10
    test('Does not notify for unchanged values', () {
      int notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      controller.setThemeMode(ThemeMode.system);

      controller.setMessageNotifications(true);

      controller.setNotificationSounds(true);

      expect(notifications, 0);

      controller.setThemeMode(ThemeMode.dark);

      expect(notifications, 1);
    });

    // TEST 11
    test('Reset restores all default preferences', () {
      controller.setThemeMode(ThemeMode.dark);

      controller.setMessageNotifications(false);

      controller.setNotificationSounds(false);

      controller.resetPreferences();

      expect(controller.themeMode, ThemeMode.system);

      expect(controller.messageNotifications, isTrue);

      expect(controller.notificationSounds, isTrue);
    });
  });

  // ========================================
  // PREFERENCE WIDGET TESTS
  // ========================================

  group('Preference widgets', () {
    late PreferencesController controller;

    setUp(() {
      controller = PreferencesController();
    });

    tearDown(() {
      controller.dispose();
    });

    // TEST 12
    testWidgets('Appearance displays available theme modes', (tester) async {
      await launchPreferencesApp(
        tester,

        controller: controller,

        screen: const AppearanceSettingsScreen(),
      );

      expect(find.byKey(const ValueKey('theme_option_system')), findsOneWidget);

      expect(find.byKey(const ValueKey('theme_option_light')), findsOneWidget);

      expect(find.byKey(const ValueKey('theme_option_dark')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 13
    testWidgets('Selecting dark theme updates application brightness', (
      tester,
    ) async {
      await launchPreferencesApp(
        tester,

        controller: controller,

        screen: const AppearanceSettingsScreen(),
      );

      await tapVisible(tester, find.byKey(const ValueKey('theme_option_dark')));

      expect(controller.themeMode, ThemeMode.dark);

      final context = tester.element(find.text('Appearance'));

      expect(Theme.of(context).brightness, Brightness.dark);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 14
    testWidgets('Selecting light theme updates application brightness', (
      tester,
    ) async {
      controller.setThemeMode(ThemeMode.dark);

      await launchPreferencesApp(
        tester,

        controller: controller,

        screen: const AppearanceSettingsScreen(),
      );

      await tapVisible(
        tester,

        find.byKey(const ValueKey('theme_option_light')),
      );

      expect(controller.themeMode, ThemeMode.light);

      final context = tester.element(find.text('Appearance'));

      expect(Theme.of(context).brightness, Brightness.light);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 15
    testWidgets('Message preference disables sound control', (tester) async {
      await launchPreferencesApp(
        tester,

        controller: controller,

        screen: const NotificationSettingsScreen(),
      );

      await tapVisible(
        tester,

        find.byKey(const Key('message_notifications_switch')),
      );

      expect(controller.messageNotifications, isFalse);

      final soundSwitch = tester.widget<SwitchListTile>(
        find.byKey(const Key('notification_sounds_switch')),
      );

      expect(soundSwitch.value, isFalse);

      expect(soundSwitch.onChanged, isNull);

      expect(controller.securityWarningsEnabled, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 16
    testWidgets('Restore preferences dialog resets controller', (tester) async {
      controller.setThemeMode(ThemeMode.dark);

      controller.setMessageNotifications(false);

      controller.setNotificationSounds(false);

      await launchPreferencesApp(
        tester,

        controller: controller,

        screen: const AppearanceSettingsScreen(),
      );

      await tapVisible(
        tester,

        find.byKey(const Key('reset_preferences_button')),
      );

      expect(find.text('Reset preferences?'), findsOneWidget);

      await tester.tap(find.text('Reset'));

      await tester.pumpAndSettle();

      expect(controller.themeMode, ThemeMode.system);

      expect(controller.messageNotifications, isTrue);

      expect(controller.notificationSounds, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
