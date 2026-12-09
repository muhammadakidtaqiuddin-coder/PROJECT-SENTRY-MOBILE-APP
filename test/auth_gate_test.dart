import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/auth_gate.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

import 'package:project_sentry_mobile_app/providers/auth_controller.dart';
import 'package:project_sentry_mobile_app/providers/auth_scope.dart';

import 'package:project_sentry_mobile_app/screens/auth/auth_session_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/register_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/forgot_password_screen.dart';

import 'auth_controller_test.dart' show FakeAuthService;

// ==========================================
// FICTIONAL AUTHENTICATED USER
// ==========================================

const gateTestUser = AuthUser(
  uid: 'gate_test_user_001',
  email: 'gate@example.com',
  displayName: 'Gate Test User',
);

// ==========================================
// TEST HELPERS
// ==========================================

Future<void> flushAuthEvents(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> launchAuthGate(
  WidgetTester tester,
  AuthController controller, {
  Widget child = const AuthGate(),
}) async {
  await tester.pumpWidget(
    AuthScope(
      controller: controller,

      child: MaterialApp(home: child, routes: AppRoutes.authenticatedRoutes),
    ),
  );
}

// ==========================================
// AUTHENTICATION GATE TESTS
// ==========================================

void main() {
  late FakeAuthService service;

  late AuthController controller;

  setUp(() {
    service = FakeAuthService();

    controller = AuthController(service: service);
  });

  tearDown(() async {
    controller.dispose();

    await service.dispose();
  });

  group('Authentication gate', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Displays loading screen while '
        'session is initialising', (tester) async {
      await launchAuthGate(tester, controller);

      expect(find.byType(AuthSessionLoadingScreen), findsOneWidget);

      expect(find.byType(LoginScreen), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('Displays login for unauthenticated session', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(null);

      await flushAuthEvents(tester);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(AuthSessionLoadingScreen), findsNothing);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('Displays authenticated area for '
        'restored user session', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(gateTestUser);

      await flushAuthEvents(tester);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.text('gate@example.com'), findsOneWidget);

      expect(find.byType(LoginScreen), findsNothing);
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('Session transition updates '
        'the displayed interface', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(null);

      await flushAuthEvents(tester);

      expect(find.byType(LoginScreen), findsOneWidget);

      service.emitUser(gateTestUser);

      await flushAuthEvents(tester);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.byType(LoginScreen), findsNothing);
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('Logout returns to login screen', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(gateTestUser);

      await flushAuthEvents(tester);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      await tester.tap(find.text('Log Out'));

      await tester.pumpAndSettle();

      expect(controller.isAuthenticated, isFalse);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('Session error displays unavailable screen', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(gateTestUser);

      await flushAuthEvents(tester);

      service.emitError();

      await flushAuthEvents(tester);

      expect(find.byType(AuthSessionErrorScreen), findsOneWidget);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);

      expect(find.text('Authentication unavailable'), findsOneWidget);
    });

    // ======================================
    // TEST 07
    // ======================================

    testWidgets('Unauthenticated user cannot access '
        'protected home route', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(null);

      await flushAuthEvents(tester);

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );

      navigator.pushNamed(AppRoutes.home);

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(MainNavigation), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);
    });

    // ======================================
    // TEST 08
    // ======================================

    testWidgets('Unauthenticated user can access '
        'registration route', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(null);

      await flushAuthEvents(tester);

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );

      navigator.pushNamed(AppRoutes.register);

      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
    });

    // ======================================
    // TEST 09
    // ======================================

    testWidgets('Unauthenticated user can access '
        'password reset route', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(null);

      await flushAuthEvents(tester);

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );

      navigator.pushNamed(AppRoutes.forgotPassword);

      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    });

    // ======================================
    // TEST 10
    // ======================================

    testWidgets('Authenticated user does not reopen '
        'login interface through named route', (tester) async {
      await launchAuthGate(tester, controller);

      service.emitUser(gateTestUser);

      await flushAuthEvents(tester);

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );

      navigator.pushNamed(AppRoutes.login);

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.byType(MainNavigation), findsNothing);
    });
  });
}
