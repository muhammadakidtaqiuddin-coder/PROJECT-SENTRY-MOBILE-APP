import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/main.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';

import 'package:project_sentry_mobile_app/screens/auth/auth_session_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/register_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/forgot_password_screen.dart';

import 'auth_controller_test.dart' show FakeAuthService;

// ==========================================
// FICTIONAL TEST USERS
// ==========================================

const sessionUser = AuthUser(
  uid: 'session_user_001',
  email: 'session@example.com',
);

const secondSessionUser = AuthUser(
  uid: 'session_user_002',
  email: 'second@example.com',
);

// ==========================================
// EXTENDED FAKE AUTHENTICATION SERVICE
// ==========================================

class FakeSessionService extends FakeAuthService {
  int signOutCalls = 0;

  bool failSignOut = false;

  Completer<AuthResult>? pendingSignOut;

  @override
  Future<AuthResult> signOut() async {
    signOutCalls++;

    if (failSignOut) {
      return const AuthResult.failure(
        code: 'network-request-failed',
        description: 'Unable to sign out. Try again.',
      );
    }

    final pending = pendingSignOut;

    if (pending != null) {
      final result = await pending.future;

      if (result.isSuccess) {
        emitUser(null);
      }

      return result;
    }

    return super.signOut();
  }
}

// ==========================================
// TEST HELPERS
// ==========================================

Future<void> launchApplication(
  WidgetTester tester,
  FakeSessionService service, {
  AuthUser? user,
}) async {
  await tester.pumpWidget(MyApp(authService: service));

  service.emitUser(user);

  await tester.pump();
  await tester.pumpAndSettle();
}

NavigatorState getNavigator(WidgetTester tester) {
  return tester.state<NavigatorState>(find.byType(Navigator).first);
}

Future<void> openRoute(WidgetTester tester, String route) async {
  getNavigator(tester).pushNamed(route);

  await tester.pumpAndSettle();
}

Future<void> logout(WidgetTester tester) async {
  final button = find.text('Log Out');

  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
}

// ==========================================
// SESSION NAVIGATION TESTS
// ==========================================

void main() {
  late FakeSessionService service;

  setUp(() {
    service = FakeSessionService();
  });

  tearDown(() async {
    await service.dispose();
  });

  group('Authentication session navigation', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Unauthenticated session starts at root login', (tester) async {
      await launchApplication(tester, service);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(getNavigator(tester).canPop(), isFalse);
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('Successful login resets navigation history', (tester) async {
      await launchApplication(tester, service);

      final fields = find.byType(TextFormField);

      await tester.enterText(fields.at(0), 'session@example.com');

      await tester.enterText(fields.at(1), 'ExamplePassword123!');

      final button = find.text('Sign In');

      await tester.ensureVisible(button);
      await tester.tap(button);

      await tester.pumpAndSettle();

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.byType(LoginScreen), findsNothing);

      expect(getNavigator(tester).canPop(), isFalse);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('Registration removes obsolete authentication routes', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await openRoute(tester, AppRoutes.register);

      expect(find.byType(RegisterScreen), findsOneWidget);

      expect(getNavigator(tester).canPop(), isTrue);

      final fields = find.byType(TextFormField);

      await tester.enterText(fields.at(0), 'registration@example.com');

      await tester.enterText(fields.at(1), 'ExamplePassword123!');

      await tester.enterText(fields.at(2), 'ExamplePassword123!');

      final button = find.text('Create Account');

      await tester.ensureVisible(button);
      await tester.tap(button);

      await tester.pumpAndSettle();

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.byType(RegisterScreen, skipOffstage: false), findsNothing);

      expect(getNavigator(tester).canPop(), isFalse);
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('Logout returns to login after registration', (tester) async {
      await launchApplication(tester, service);

      await openRoute(tester, AppRoutes.register);

      await service.register(
        email: 'registration@example.com',
        password: 'ExamplePassword123!',
      );

      await tester.pumpAndSettle();

      await logout(tester);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(RegisterScreen), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);

      expect(getNavigator(tester).canPop(), isFalse);

      expect(service.signOutCalls, 1);
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('External session termination clears nested routes', (
      tester,
    ) async {
      await launchApplication(tester, service, user: sessionUser);

      await openRoute(tester, AppRoutes.home);

      expect(getNavigator(tester).canPop(), isTrue);

      service.emitUser(null);

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(
        find.byType(AuthenticatedSessionScreen, skipOffstage: false),
        findsNothing,
      );

      expect(getNavigator(tester).canPop(), isFalse);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('Failed logout preserves authenticated session', (
      tester,
    ) async {
      service.failSignOut = true;

      await launchApplication(tester, service, user: sessionUser);

      final navigator = getNavigator(tester);

      await logout(tester);
      await tester.pumpAndSettle();

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.text('Unable to sign out. Try again.'), findsOneWidget);

      expect(getNavigator(tester), same(navigator));

      expect(service.signOutCalls, 1);
    });

    // ======================================
    // TEST 07
    // ======================================

    testWidgets('Loading updates do not recreate navigation', (tester) async {
      service.pendingSignOut = Completer<AuthResult>();

      await launchApplication(tester, service, user: sessionUser);

      final navigator = getNavigator(tester);

      await logout(tester);

      expect(getNavigator(tester), same(navigator));

      expect(service.signOutCalls, 1);

      service.pendingSignOut!.complete(const AuthResult.success());

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(getNavigator(tester), isNot(same(navigator)));
    });

    // ======================================
    // TEST 08
    // ======================================

    testWidgets('Repeated unauthenticated event preserves reset route', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await openRoute(tester, AppRoutes.forgotPassword);

      final navigator = getNavigator(tester);

      service.emitUser(null);

      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      expect(getNavigator(tester), same(navigator));
    });

    // ======================================
    // TEST 09
    // ======================================

    testWidgets('Switching authenticated user resets navigation', (
      tester,
    ) async {
      await launchApplication(tester, service, user: sessionUser);

      await openRoute(tester, AppRoutes.home);

      final navigator = getNavigator(tester);

      service.emitUser(secondSessionUser);

      await tester.pumpAndSettle();

      expect(find.text('second@example.com'), findsOneWidget);

      expect(find.text('session@example.com'), findsNothing);

      expect(getNavigator(tester), isNot(same(navigator)));

      expect(getNavigator(tester).canPop(), isFalse);
    });

    // ======================================
    // TEST 10
    // ======================================

    testWidgets('Restored session opens authenticated root', (tester) async {
      await launchApplication(tester, service, user: sessionUser);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.text('session@example.com'), findsOneWidget);

      expect(find.byType(LoginScreen), findsNothing);

      expect(getNavigator(tester).canPop(), isFalse);
    });
  });
}
