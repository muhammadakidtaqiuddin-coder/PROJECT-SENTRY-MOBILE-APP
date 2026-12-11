import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/auth_gate.dart';

import 'package:project_sentry_mobile_app/providers/auth_controller.dart';
import 'package:project_sentry_mobile_app/providers/auth_scope.dart';

import 'package:project_sentry_mobile_app/screens/auth/forgot_password_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';

import 'auth_controller_test.dart' show FakeAuthService;

// ==========================================
// EXTENDED FAKE AUTHENTICATION SERVICE
// ==========================================

class FakePasswordResetService extends FakeAuthService {
  int resetCalls = 0;

  String? receivedEmail;

  bool failReset = false;

  bool throwOnReset = false;

  bool simulateUnknownAccount = false;

  Completer<AuthResult>? pendingReset;

  @override
  Future<AuthResult> sendPasswordReset({required String email}) async {
    resetCalls++;

    receivedEmail = email;

    if (throwOnReset) {
      throw StateError('Simulated password reset failure');
    }

    final pending = pendingReset;

    if (pending != null) {
      return await pending.future;
    }

    if (failReset) {
      return const AuthResult.failure(
        code: 'network-request-failed',
        description:
            'Unable to connect. Check your '
            'internet connection and try again.',
      );
    }

    if (simulateUnknownAccount) {
      return const AuthResult.success(
        message:
            'If an account exists for this email, '
            'password reset instructions will be sent.',
      );
    }

    return super.sendPasswordReset(email: email);
  }
}

// ==========================================
// TEST HELPERS
// ==========================================

Future<void> launchPasswordReset(
  WidgetTester tester,
  AuthController controller,
  FakePasswordResetService service,
) async {
  await tester.pumpWidget(
    AuthScope(
      controller: controller,
      child: MaterialApp(
        home: const AuthGate(unauthenticatedPage: ForgotPasswordScreen()),
        routes: AppRoutes.authenticatedRoutes,
      ),
    ),
  );

  service.emitUser(null);

  await tester.pump();
  await tester.pump();
}

Future<void> enterResetEmail(
  WidgetTester tester, {
  String email = 'test@example.com',
}) async {
  await tester.enterText(find.byType(TextFormField), email);

  await tester.pump();
}

Future<void> submitPasswordReset(WidgetTester tester) async {
  final button = find.text('Send Reset Link');

  await tester.ensureVisible(button);

  await tester.tap(button);

  await tester.pump();
}

// ==========================================
// PASSWORD RESET TESTS
// ==========================================

void main() {
  late FakePasswordResetService service;

  late AuthController controller;

  setUp(() {
    service = FakePasswordResetService();

    controller = AuthController(service: service);
  });

  tearDown(() async {
    controller.dispose();

    await service.dispose();
  });

  group('Firebase password reset integration', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Displays password reset interface', (tester) async {
      await launchPasswordReset(tester, controller, service);

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      expect(find.text('Forgot password?'), findsOneWidget);

      expect(find.text('Send Reset Link'), findsOneWidget);

      expect(find.byType(TextFormField), findsOneWidget);
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('Rejects empty email address', (tester) async {
      await launchPasswordReset(tester, controller, service);

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      expect(service.resetCalls, 0);

      expect(find.text('Email address is required.'), findsOneWidget);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('Rejects invalid email address', (tester) async {
      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester, email: 'invalid-email');

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      expect(service.resetCalls, 0);

      expect(find.text('Please enter a valid email address.'), findsOneWidget);
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('Successful request displays generic confirmation', (
      tester,
    ) async {
      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester);

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      expect(service.resetCalls, 1);

      expect(find.text('Password reset requested'), findsOneWidget);

      expect(
        find.textContaining('If an account exists for this email'),
        findsOneWidget,
      );

      expect(controller.isAuthenticated, isFalse);
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('Unknown account receives generic confirmation', (
      tester,
    ) async {
      service.simulateUnknownAccount = true;

      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester, email: 'unknown@example.com');

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      expect(find.text('Password reset requested'), findsOneWidget);

      expect(
        find.textContaining('If an account exists for this email'),
        findsOneWidget,
      );

      expect(controller.isAuthenticated, isFalse);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('Displays network error safely', (tester) async {
      service.failReset = true;

      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester);

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('password_reset_error_message')),
        findsOneWidget,
      );

      expect(
        find.textContaining('Check your internet connection'),
        findsOneWidget,
      );

      expect(controller.isLoading, isFalse);
    });

    // ======================================
    // TEST 07
    // ======================================

    testWidgets('Displays loading state during request', (tester) async {
      service.pendingReset = Completer<AuthResult>();

      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester);

      await submitPasswordReset(tester);

      expect(controller.isLoading, isTrue);

      expect(find.text('Please wait...'), findsOneWidget);

      service.pendingReset!.complete(const AuthResult.success());

      await tester.pumpAndSettle();

      expect(controller.isLoading, isFalse);

      expect(find.text('Password reset requested'), findsOneWidget);
    });

    // ======================================
    // TEST 08
    // ======================================

    testWidgets('Prevents duplicate reset requests', (tester) async {
      service.pendingReset = Completer<AuthResult>();

      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester);

      await submitPasswordReset(tester);

      final loadingButton = find.widgetWithText(FilledButton, 'Please wait...');

      expect(tester.widget<FilledButton>(loadingButton).onPressed, isNull);

      expect(service.resetCalls, 1);

      service.pendingReset!.complete(const AuthResult.success());

      await tester.pumpAndSettle();
    });

    // ======================================
    // TEST 09
    // ======================================

    testWidgets('Allows retry after failed reset request', (tester) async {
      service.failReset = true;

      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester);

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('password_reset_error_message')),
        findsOneWidget,
      );

      service.failReset = false;

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      expect(service.resetCalls, 2);

      expect(find.text('Password reset requested'), findsOneWidget);
    });

    // ======================================
    // TEST 10
    // ======================================

    testWidgets('Handles unexpected service exception', (tester) async {
      service.throwOnReset = true;

      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester);

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Authentication could not be completed. '
          'Please try again.',
        ),
        findsOneWidget,
      );

      expect(controller.isLoading, isFalse);
    });

    // ======================================
    // TEST 11
    // ======================================

    testWidgets('Back to Sign In returns to login screen', (tester) async {
      await launchPasswordReset(tester, controller, service);

      final button = find.text('Back to Sign In');

      await tester.ensureVisible(button);

      await tester.tap(button);

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(ForgotPasswordScreen), findsNothing);
    });

    // ======================================
    // TEST 12
    // ======================================

    testWidgets('Confirmation returns user to login screen', (tester) async {
      await launchPasswordReset(tester, controller, service);

      await enterResetEmail(tester);

      await submitPasswordReset(tester);

      await tester.pumpAndSettle();

      await tester.tap(find.text('OK'));

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(ForgotPasswordScreen), findsNothing);

      expect(controller.isAuthenticated, isFalse);
    });
  });
}
