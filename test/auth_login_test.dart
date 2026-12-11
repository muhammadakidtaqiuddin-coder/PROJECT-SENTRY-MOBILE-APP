import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/auth_gate.dart';

import 'package:project_sentry_mobile_app/providers/auth_controller.dart';
import 'package:project_sentry_mobile_app/providers/auth_scope.dart';

import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/auth_session_screen.dart';

import 'auth_controller_test.dart' show FakeAuthService, testUser;

// ==========================================
// TEST HELPERS
// ==========================================

Future<void> launchLogin(
  WidgetTester tester,
  AuthController controller,
  FakeAuthService service,
) async {
  await tester.pumpWidget(
    AuthScope(
      controller: controller,

      child: MaterialApp(
        home: const AuthGate(),

        routes: AppRoutes.authenticatedRoutes,
      ),
    ),
  );

  service.emitUser(null);

  await tester.pump();
  await tester.pump();
}

Future<void> enterCredentials(
  WidgetTester tester, {
  String email = 'test@example.com',
  String password = 'ExamplePassword123!',
}) async {
  final fields = find.byType(TextFormField);

  await tester.enterText(fields.at(0), email);

  await tester.enterText(fields.at(1), password);

  await tester.pump();
}

Future<void> submitLogin(WidgetTester tester) async {
  final button = find.text('Sign In');

  await tester.ensureVisible(button);

  await tester.tap(button);

  await tester.pump();
}

// ==========================================
// LOGIN INTEGRATION TESTS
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

  group('Firebase login integration', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Displays Firebase login interface', (tester) async {
      await launchLogin(tester, controller, service);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.text('Welcome back'), findsOneWidget);

      expect(find.text('Sign In'), findsOneWidget);

      expect(find.textContaining('Prototype mode'), findsNothing);
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('Empty credentials do not call authentication service', (
      tester,
    ) async {
      await launchLogin(tester, controller, service);

      await submitLogin(tester);

      await tester.pumpAndSettle();

      expect(service.signInCalls, 0);

      expect(controller.isAuthenticated, isFalse);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('Invalid email does not call authentication service', (
      tester,
    ) async {
      await launchLogin(tester, controller, service);

      await enterCredentials(tester, email: 'invalid-email');

      await submitLogin(tester);

      await tester.pumpAndSettle();

      expect(service.signInCalls, 0);
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('Successful login opens authenticated session', (tester) async {
      await launchLogin(tester, controller, service);

      await enterCredentials(tester);

      await submitLogin(tester);

      await tester.pumpAndSettle();

      expect(service.signInCalls, 1);

      expect(controller.isAuthenticated, isTrue);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.byType(LoginScreen), findsNothing);
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('Invalid credentials display safe error message', (
      tester,
    ) async {
      service.failSignIn = true;

      await launchLogin(tester, controller, service);

      await enterCredentials(tester);

      await submitLogin(tester);

      await tester.pumpAndSettle();

      expect(find.text('Invalid email address or password.'), findsOneWidget);

      expect(controller.isAuthenticated, isFalse);

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('Displays loading state during authentication', (tester) async {
      service.pendingSignIn = Completer<AuthResult>();

      await launchLogin(tester, controller, service);

      await enterCredentials(tester);

      await submitLogin(tester);

      expect(controller.isLoading, isTrue);

      expect(find.text('Signing in...'), findsOneWidget);

      service.pendingSignIn!.complete(const AuthResult.success(user: testUser));

      await tester.pumpAndSettle();

      expect(controller.isLoading, isFalse);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);
    });

    // ======================================
    // TEST 07
    // ======================================

    testWidgets('Prevents duplicate login submissions', (tester) async {
      service.pendingSignIn = Completer<AuthResult>();

      await launchLogin(tester, controller, service);

      await enterCredentials(tester);

      await submitLogin(tester);

      final loadingButton = find.widgetWithText(FilledButton, 'Signing in...');

      expect(tester.widget<FilledButton>(loadingButton).onPressed, isNull);

      expect(service.signInCalls, 1);

      service.pendingSignIn!.complete(const AuthResult.success(user: testUser));

      await tester.pumpAndSettle();
    });

    // ======================================
    // TEST 08
    // ======================================

    testWidgets('Allows retry after authentication failure', (tester) async {
      service.failSignIn = true;

      await launchLogin(tester, controller, service);

      await enterCredentials(tester);

      await submitLogin(tester);

      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_error_message')), findsOneWidget);

      service.failSignIn = false;

      await enterCredentials(tester);

      await submitLogin(tester);

      await tester.pumpAndSettle();

      expect(service.signInCalls, 2);

      expect(controller.isAuthenticated, isTrue);
    });

    // ======================================
    // TEST 09
    // ======================================

    testWidgets('Unexpected authentication failure is handled', (tester) async {
      service.throwOnSignIn = true;

      await launchLogin(tester, controller, service);

      await enterCredentials(tester);

      await submitLogin(tester);

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Authentication could not be completed. '
          'Please try again.',
        ),
        findsOneWidget,
      );

      expect(controller.isLoading, isFalse);

      expect(controller.isAuthenticated, isFalse);
    });

    // ======================================
    // TEST 10
    // ======================================

    testWidgets('Password is cleared after failed authentication', (
      tester,
    ) async {
      service.failSignIn = true;

      await launchLogin(tester, controller, service);

      await enterCredentials(tester);

      await submitLogin(tester);

      await tester.pumpAndSettle();

      final passwordField = tester.widget<TextFormField>(
        find.byType(TextFormField).at(1),
      );

      expect(passwordField.controller?.text, isEmpty);
    });
  });
}
