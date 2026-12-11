import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/auth_gate.dart';

import 'package:project_sentry_mobile_app/providers/auth_controller.dart';
import 'package:project_sentry_mobile_app/providers/auth_scope.dart';

import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/register_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/auth_session_screen.dart';

import 'auth_controller_test.dart' show FakeAuthService;

// ==========================================
// FICTIONAL REGISTRATION USER
// ==========================================

const registrationTestUser = AuthUser(
  uid: 'registration_test_user_001',
  email: 'newuser@example.com',
);

// ==========================================
// EXTENDED FAKE AUTHENTICATION SERVICE
// ==========================================

class FakeRegistrationService extends FakeAuthService {
  int registerCalls = 0;

  bool failRegistration = false;

  bool throwOnRegistration = false;

  String? receivedEmail;

  Completer<AuthResult>? pendingRegistration;

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
  }) async {
    registerCalls++;

    receivedEmail = email;

    if (throwOnRegistration) {
      throw StateError('Simulated registration failure');
    }

    final pending = pendingRegistration;

    if (pending != null) {
      final result = await pending.future;

      if (result.isSuccess && result.user != null) {
        emitUser(result.user);
      }

      return result;
    }

    if (failRegistration) {
      return const AuthResult.failure(
        code: 'email-already-in-use',

        description:
            'Unable to register with this email. '
            'Try signing in or resetting your password.',
      );
    }

    return super.register(email: email, password: password);
  }
}

// ==========================================
// TEST HELPERS
// ==========================================

Future<void> launchRegistration(
  WidgetTester tester,
  AuthController controller,
  FakeRegistrationService service,
) async {
  await tester.pumpWidget(
    AuthScope(
      controller: controller,

      child: MaterialApp(
        home: const AuthGate(unauthenticatedPage: RegisterScreen()),

        routes: AppRoutes.authenticatedRoutes,
      ),
    ),
  );

  service.emitUser(null);

  await tester.pump();
  await tester.pump();
}

Future<void> enterRegistrationDetails(
  WidgetTester tester, {
  String email = 'newuser@example.com',
  String password = 'ExamplePassword123!',
  String? confirmation,
}) async {
  final fields = find.byType(TextFormField);

  await tester.enterText(fields.at(0), email);

  await tester.enterText(fields.at(1), password);

  await tester.enterText(fields.at(2), confirmation ?? password);

  await tester.pump();
}

Future<void> submitRegistration(WidgetTester tester) async {
  final button = find.text('Create Account');

  await tester.ensureVisible(button);

  await tester.tap(button);

  await tester.pump();
}

// ==========================================
// REGISTRATION TESTS
// ==========================================

void main() {
  late FakeRegistrationService service;

  late AuthController controller;

  setUp(() {
    service = FakeRegistrationService();

    controller = AuthController(service: service);
  });

  tearDown(() async {
    controller.dispose();

    await service.dispose();
  });

  group('Firebase registration integration', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Displays Firebase registration interface', (tester) async {
      await launchRegistration(tester, controller, service);

      expect(find.byType(RegisterScreen), findsOneWidget);

      expect(find.text('Create account'), findsOneWidget);

      expect(find.byType(TextFormField), findsNWidgets(3));

      expect(find.text('Full name'), findsNothing);

      expect(find.textContaining('Prototype mode'), findsNothing);
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('Empty form does not create an account', (tester) async {
      await launchRegistration(tester, controller, service);

      await submitRegistration(tester);

      await tester.pumpAndSettle();

      expect(service.registerCalls, 0);

      expect(controller.isAuthenticated, isFalse);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('Rejects invalid email address', (tester) async {
      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(tester, email: 'invalid-email');

      await submitRegistration(tester);

      await tester.pumpAndSettle();

      expect(service.registerCalls, 0);
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('Rejects password shorter than eight characters', (
      tester,
    ) async {
      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(tester, password: 'abc123');

      await submitRegistration(tester);

      await tester.pumpAndSettle();

      expect(service.registerCalls, 0);

      expect(
        find.text('Password must contain at least 8 characters.'),
        findsOneWidget,
      );
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('Rejects mismatched passwords', (tester) async {
      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(
        tester,

        password: 'ExamplePassword123!',

        confirmation: 'DifferentPassword123!',
      );

      await submitRegistration(tester);

      await tester.pumpAndSettle();

      expect(service.registerCalls, 0);

      expect(find.text('Passwords do not match.'), findsOneWidget);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('Successful registration establishes session', (tester) async {
      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(tester);

      await submitRegistration(tester);

      await tester.pumpAndSettle();

      expect(service.registerCalls, 1);

      expect(controller.isAuthenticated, isTrue);

      expect(controller.currentUser?.email, 'newuser@example.com');

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.byType(RegisterScreen), findsNothing);
    });

    // ======================================
    // TEST 07
    // ======================================

    testWidgets('Handles duplicate email registration safely', (tester) async {
      service.failRegistration = true;

      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(tester);

      await submitRegistration(tester);

      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('registration_error_message')),
        findsOneWidget,
      );

      expect(
        find.textContaining('Unable to register with this email.'),
        findsOneWidget,
      );

      expect(controller.isAuthenticated, isFalse);
    });

    // ======================================
    // TEST 08
    // ======================================

    testWidgets('Displays loading state during registration', (tester) async {
      service.pendingRegistration = Completer<AuthResult>();

      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(tester);

      await submitRegistration(tester);

      expect(controller.isLoading, isTrue);

      expect(find.text('Please wait...'), findsOneWidget);

      service.pendingRegistration!.complete(
        const AuthResult.success(user: registrationTestUser),
      );

      await tester.pumpAndSettle();

      expect(controller.isLoading, isFalse);

      expect(controller.isAuthenticated, isTrue);
    });

    // ======================================
    // TEST 09
    // ======================================

    testWidgets('Prevents duplicate registration submissions', (tester) async {
      service.pendingRegistration = Completer<AuthResult>();

      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(tester);

      await submitRegistration(tester);

      final loadingButton = find.widgetWithText(FilledButton, 'Please wait...');

      expect(tester.widget<FilledButton>(loadingButton).onPressed, isNull);

      expect(service.registerCalls, 1);

      service.pendingRegistration!.complete(
        const AuthResult.success(user: registrationTestUser),
      );

      await tester.pumpAndSettle();
    });

    // ======================================
    // TEST 10
    // ======================================

    testWidgets('Unexpected registration exception is handled', (tester) async {
      service.throwOnRegistration = true;

      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(tester);

      await submitRegistration(tester);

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
    // TEST 11
    // ======================================

    testWidgets('Clears password fields after failed registration', (
      tester,
    ) async {
      service.failRegistration = true;

      await launchRegistration(tester, controller, service);

      await enterRegistrationDetails(tester);

      await submitRegistration(tester);

      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);

      final passwordField = tester.widget<TextFormField>(fields.at(1));

      final confirmPasswordField = tester.widget<TextFormField>(fields.at(2));

      expect(passwordField.controller?.text, isEmpty);

      expect(confirmPasswordField.controller?.text, isEmpty);
    });

    // ======================================
    // TEST 12
    // ======================================

    testWidgets('Existing account link opens login screen', (tester) async {
      await launchRegistration(tester, controller, service);

      final loginButton = find.text('Sign In');

      await tester.ensureVisible(loginButton);

      await tester.tap(loginButton);

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(RegisterScreen), findsNothing);
    });
  });
}
