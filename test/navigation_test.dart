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

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(destination('Settings'));

  await tester.pumpAndSettle();
}

Future<void> openLogoutDialog(WidgetTester tester) async {
  await openSettings(tester);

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
}

void main() {
  group('Main navigation', () {
    // TEST 01
    testWidgets('Chats is the default tab', (tester) async {
      await launchMainNavigation(tester);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 0);

      expect(find.text('Aisyah Rahman'), findsOneWidget);

      expect(find.byKey(const Key('chat_search_field')), findsOneWidget);
    });

    // TEST 02
    testWidgets('Contacts tab can be opened', (tester) async {
      await launchMainNavigation(tester);

      await tester.tap(destination('Contacts'));

      await tester.pumpAndSettle();

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 1);

      expect(find.text('5 contacts'), findsOneWidget);
    });

    // TEST 03
    testWidgets('Settings tab can be opened', (tester) async {
      await launchMainNavigation(tester);

      await openSettings(tester);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 2);

      expect(find.text('Demo User'), findsOneWidget);
    });

    // TEST 04
    testWidgets('New conversation opens Contacts', (tester) async {
      await launchMainNavigation(tester);

      await tester.tap(find.byKey(const Key('new_conversation_fab')));

      await tester.pumpAndSettle();

      expect(find.text('5 contacts'), findsOneWidget);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 1);
    });

    // TEST 05
    testWidgets('All three tab screens remain mounted', (tester) async {
      await launchMainNavigation(tester);

      expect(find.byType(ChatsScreen, skipOffstage: false), findsOneWidget);

      expect(find.byType(ContactsScreen, skipOffstage: false), findsOneWidget);

      expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);
    });

    // TEST 06
    testWidgets('Confirmed logout returns to login', (tester) async {
      await launchMainNavigation(tester);

      await openLogoutDialog(tester);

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

    // TEST 07
    testWidgets('Cancelling logout preserves the session', (tester) async {
      await launchMainNavigation(tester);

      await openLogoutDialog(tester);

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
