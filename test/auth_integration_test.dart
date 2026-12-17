import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/main.dart';
import 'package:project_sentry_mobile_app/models/auth_result.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

import 'package:project_sentry_mobile_app/screens/auth/auth_session_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/register_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/forgot_password_screen.dart';

import 'auth_controller_test.dart' show FakeAuthService;

// ==========================================
// FICTIONAL INTEGRATION TEST ACCOUNTS
// ==========================================

const integrationEmail = 'integration@example.com';

const integrationPassword = 'ExamplePassword123!';

const alternativeEmail = 'alternative@example.com';

const alternativePassword = 'AlternativePassword123!';

// ==========================================
// STATEFUL INTEGRATION TEST SERVICE
// ==========================================

class FakeIntegrationAuthService extends FakeAuthService {
  final Map<String, String> _accounts = {
    integrationEmail: integrationPassword,
    alternativeEmail: alternativePassword,
  };

  int registrationRequests = 0;

  int loginRequests = 0;

  int resetRequests = 0;

  int logoutRequests = 0;

  bool simulateNetworkFailure = false;

  AuthResult _networkFailure() {
    return const AuthResult.failure(
      code: 'network-request-failed',
      description:
          'Unable to connect. Check your internet connection '
          'and try again.',
    );
  }

  AuthUser _createUser(String email) {
    return AuthUser(uid: 'integration_user_$email', email: email);
  }

  // ========================================
  // ACCOUNT REGISTRATION
  // ========================================

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
  }) async {
    registrationRequests++;

    if (simulateNetworkFailure) {
      return _networkFailure();
    }

    final normalisedEmail = email.trim().toLowerCase();

    if (_accounts.containsKey(normalisedEmail)) {
      return const AuthResult.failure(
        code: 'email-already-in-use',
        description:
            'Unable to register with this email. '
            'Try signing in or resetting your password.',
      );
    }

    _accounts[normalisedEmail] = password;

    final user = _createUser(normalisedEmail);

    emitUser(user);

    return AuthResult.success(
      user: user,
      message: 'Account created successfully.',
    );
  }

  // ========================================
  // ACCOUNT LOGIN
  // ========================================

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    loginRequests++;

    if (simulateNetworkFailure) {
      return _networkFailure();
    }

    final normalisedEmail = email.trim().toLowerCase();

    if (_accounts[normalisedEmail] != password) {
      return const AuthResult.failure(
        code: 'invalid-credential',
        description: 'Invalid email address or password.',
      );
    }

    final user = _createUser(normalisedEmail);

    emitUser(user);

    return AuthResult.success(user: user, message: 'Signed in successfully.');
  }

  // ========================================
  // PASSWORD RESET
  // ========================================

  @override
  Future<AuthResult> sendPasswordReset({required String email}) async {
    resetRequests++;

    if (simulateNetworkFailure) {
      return _networkFailure();
    }

    return const AuthResult.success(
      message:
          'If an account exists for this email, '
          'password reset instructions will be sent.',
    );
  }

  // ========================================
  // SIMULATED PASSWORD RESET COMPLETION
  // ========================================

  void completePasswordReset({
    required String email,
    required String newPassword,
  }) {
    final normalisedEmail = email.trim().toLowerCase();

    if (!_accounts.containsKey(normalisedEmail)) {
      throw StateError('Test account does not exist.');
    }

    _accounts[normalisedEmail] = newPassword;
  }

  // ========================================
  // ACCOUNT LOGOUT
  // ========================================

  @override
  Future<AuthResult> signOut() async {
    logoutRequests++;

    return super.signOut();
  }
}

// ==========================================
// APPLICATION TEST HELPERS
// ==========================================

Future<void> launchApplication(
  WidgetTester tester,
  FakeIntegrationAuthService service, {
  AuthUser? user,
}) async {
  await tester.pumpWidget(MyApp(authService: service));

  service.emitUser(user);

  await tester.pump();
  await tester.pumpAndSettle();
}

Future<void> tapAction(WidgetTester tester, String label) async {
  final action = find.text(label);

  await tester.ensureVisible(action);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> enterLoginCredentials(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  final fields = find.byType(TextFormField);

  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);

  await tester.pump();
}

Future<void> signIn(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await enterLoginCredentials(tester, email: email, password: password);

  await tapAction(tester, 'Sign In');
}

Future<void> registerAccount(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await tapAction(tester, 'Create an Account');

  final fields = find.byType(TextFormField);

  await tester.enterText(fields.at(0), email);

  await tester.enterText(fields.at(1), password);

  await tester.enterText(fields.at(2), password);

  await tester.pump();

  await tapAction(tester, 'Create Account');
}

Future<void> requestPasswordReset(
  WidgetTester tester, {
  required String email,
}) async {
  await tapAction(tester, 'Forgot password?');

  await tester.enterText(find.byType(TextFormField), email);

  await tester.pump();

  await tapAction(tester, 'Send Reset Link');
}

Future<void> signOut(WidgetTester tester) async {
  await tapAction(tester, 'Log Out');
}

NavigatorState getNavigator(WidgetTester tester) {
  return tester.state<NavigatorState>(find.byType(Navigator).first);
}

// ==========================================
// AUTHENTICATION INTEGRATION TESTS
// ==========================================

void main() {
  late FakeIntegrationAuthService service;

  setUp(() {
    service = FakeIntegrationAuthService();
  });

  tearDown(() async {
    await service.dispose();
  });

  group('Complete authentication journeys', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Existing account completes login and logout journey', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.text(integrationEmail), findsOneWidget);

      await signOut(tester);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(
        find.byType(AuthenticatedSessionScreen, skipOffstage: false),
        findsNothing,
      );

      expect(service.loginRequests, 1);
      expect(service.logoutRequests, 1);
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('New account can register logout and sign in again', (
      tester,
    ) async {
      await launchApplication(tester, service);

      const newEmail = 'new-integration@example.com';

      await registerAccount(
        tester,
        email: newEmail,
        password: integrationPassword,
      );

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.text(newEmail), findsOneWidget);

      await signOut(tester);

      expect(find.byType(LoginScreen), findsOneWidget);

      await signIn(tester, email: newEmail, password: integrationPassword);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.text(newEmail), findsOneWidget);

      expect(service.registrationRequests, 1);
      expect(service.loginRequests, 1);
      expect(service.logoutRequests, 1);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('Invalid credentials can be corrected successfully', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await signIn(
        tester,
        email: integrationEmail,
        password: 'incorrect-password',
      );

      expect(find.text('Invalid email address or password.'), findsOneWidget);

      expect(find.byType(LoginScreen), findsOneWidget);

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(service.loginRequests, 2);
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('Duplicate registration can recover through login', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await registerAccount(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      expect(
        find.textContaining('Unable to register with this email.'),
        findsOneWidget,
      );

      expect(find.byType(RegisterScreen), findsOneWidget);

      await tapAction(tester, 'Sign In');

      expect(find.byType(LoginScreen), findsOneWidget);

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('Password recovery permits login with updated password', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await requestPasswordReset(tester, email: integrationEmail);

      expect(find.text('Password reset requested'), findsOneWidget);

      await tapAction(tester, 'OK');

      expect(find.byType(LoginScreen), findsOneWidget);

      const newPassword = 'UpdatedPassword123!';

      // Simulates successful completion of the
      // external Firebase password reset process.
      service.completePasswordReset(
        email: integrationEmail,
        newPassword: newPassword,
      );

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      expect(find.text('Invalid email address or password.'), findsOneWidget);

      await signIn(tester, email: integrationEmail, password: newPassword);

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(service.resetRequests, 1);
      expect(service.loginRequests, 2);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('Unknown account recovery does not establish session', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await requestPasswordReset(tester, email: 'unknown@example.com');

      expect(
        find.textContaining('If an account exists for this email'),
        findsOneWidget,
      );

      await tapAction(tester, 'OK');

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);

      expect(service.currentUser, isNull);
      expect(service.resetRequests, 1);
    });

    // ======================================
    // TEST 07
    // ======================================

    testWidgets('Login recovers after simulated network failure', (
      tester,
    ) async {
      await launchApplication(tester, service);

      service.simulateNetworkFailure = true;

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      expect(
        find.textContaining('Check your internet connection'),
        findsOneWidget,
      );

      expect(service.currentUser, isNull);

      service.simulateNetworkFailure = false;

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(service.loginRequests, 2);
    });

    // ======================================
    // TEST 08
    // ======================================

    testWidgets('Account switching removes previous session interface', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      expect(find.text(integrationEmail), findsOneWidget);

      await signOut(tester);

      await signIn(
        tester,
        email: alternativeEmail,
        password: alternativePassword,
      );

      expect(find.text(alternativeEmail), findsOneWidget);

      expect(find.text(integrationEmail, skipOffstage: false), findsNothing);

      expect(getNavigator(tester).canPop(), isFalse);
    });

    // ======================================
    // TEST 09
    // ======================================

    testWidgets('Protected route remains inaccessible after logout', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      await signOut(tester);

      getNavigator(tester).pushNamed(AppRoutes.home);

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(MainNavigation), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);
    });

    // ======================================
    // TEST 10
    // ======================================

    testWidgets('Restored session can terminate normally', (tester) async {
      await launchApplication(
        tester,
        service,
        user: const AuthUser(
          uid: 'restored_integration_user',
          email: integrationEmail,
        ),
      );

      expect(find.byType(AuthenticatedSessionScreen), findsOneWidget);

      expect(find.text(integrationEmail), findsOneWidget);

      await signOut(tester);

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(service.currentUser, isNull);

      expect(getNavigator(tester).canPop(), isFalse);
    });

    // ======================================
    // TEST 11
    // ======================================

    testWidgets('Session failure clears authenticated interface', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await signIn(
        tester,
        email: integrationEmail,
        password: integrationPassword,
      );

      service.emitError();

      await tester.pumpAndSettle();

      expect(find.byType(AuthSessionErrorScreen), findsOneWidget);

      expect(
        find.byType(AuthenticatedSessionScreen, skipOffstage: false),
        findsNothing,
      );

      service.emitUser(null);

      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    // ======================================
    // TEST 12
    // ======================================

    testWidgets('Authentication navigation does not expose messaging', (
      tester,
    ) async {
      await launchApplication(tester, service);

      await tapAction(tester, 'Create an Account');

      expect(find.byType(RegisterScreen), findsOneWidget);

      await tapAction(tester, 'Sign In');

      await tapAction(tester, 'Forgot password?');

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      await tapAction(tester, 'Back to Sign In');

      expect(find.byType(LoginScreen), findsOneWidget);

      expect(find.byType(MainNavigation), findsNothing);

      expect(find.byType(AuthenticatedSessionScreen), findsNothing);

      expect(service.currentUser, isNull);
    });
  });
}
