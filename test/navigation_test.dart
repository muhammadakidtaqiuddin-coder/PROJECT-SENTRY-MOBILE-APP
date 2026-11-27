import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';
import 'package:project_sentry_mobile_app/screens/chats/chats_screen.dart';
import 'package:project_sentry_mobile_app/screens/contacts/contacts_screen.dart';
import 'package:project_sentry_mobile_app/screens/settings/settings_screen.dart';

Future<void> launchMainNavigation(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(home: const MainNavigation(), routes: AppRoutes.routes),
  );

  await tester.pumpAndSettle();
}

Finder destination(String label) {
  return find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );
}

void main() {
  group('Main navigation', () {
    testWidgets('Chats is the default tab', (WidgetTester tester) async {
      await launchMainNavigation(tester);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 0);

      expect(find.text('No conversations yet'), findsOneWidget);
    });

    testWidgets('Contacts tab can be opened', (WidgetTester tester) async {
      await launchMainNavigation(tester);

      await tester.tap(destination('Contacts'));

      await tester.pumpAndSettle();

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 1);

      expect(find.text('No contacts yet'), findsOneWidget);
    });

    testWidgets('Settings tab can be opened', (WidgetTester tester) async {
      await launchMainNavigation(tester);

      await tester.tap(destination('Settings'));

      await tester.pumpAndSettle();

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 2);

      expect(find.text('Demo User'), findsOneWidget);
    });

    testWidgets('New Chat navigates to Contacts', (WidgetTester tester) async {
      await launchMainNavigation(tester);

      await tester.tap(find.text('New Chat'));

      await tester.pumpAndSettle();

      expect(find.text('No contacts yet'), findsOneWidget);
    });

    testWidgets('All three tab screens remain mounted', (
      WidgetTester tester,
    ) async {
      await launchMainNavigation(tester);

      expect(find.byType(ChatsScreen, skipOffstage: false), findsOneWidget);

      expect(find.byType(ContactsScreen, skipOffstage: false), findsOneWidget);

      expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);
    });

    testWidgets('Confirmed logout returns to login', (
      WidgetTester tester,
    ) async {
      await launchMainNavigation(tester);

      await tester.tap(destination('Settings'));

      await tester.pumpAndSettle();

      final logoutButton = find.text('Log Out');

      await tester.scrollUntilVisible(
        logoutButton,
        200,
        scrollable: find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        ),
      );

      await tester.tap(logoutButton);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);

      final confirmButton = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Log Out'),
      );

      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(MainNavigation), findsNothing);

      final loginContext = tester.element(find.byType(LoginScreen));

      expect(Navigator.of(loginContext).canPop(), isFalse);
    });

    testWidgets('Cancelling logout preserves the session', (
      WidgetTester tester,
    ) async {
      await launchMainNavigation(tester);

      await tester.tap(destination('Settings'));

      await tester.pumpAndSettle();

      final logoutButton = find.text('Log Out');

      await tester.scrollUntilVisible(
        logoutButton,
        200,
        scrollable: find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        ),
      );

      await tester.tap(logoutButton);
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancel'),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(MainNavigation), findsOneWidget);

      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
