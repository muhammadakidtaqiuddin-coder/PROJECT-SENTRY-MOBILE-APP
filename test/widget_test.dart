
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// Application
import 'package:project_sentry_mobile_app/main.dart';

// Core
import 'package:project_sentry_mobile_app/core/constants/app_constants.dart';
import 'package:project_sentry_mobile_app/core/utils/validators.dart';

// Navigation
import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

// Authentication screens
import 'package:project_sentry_mobile_app/screens/auth/splash_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/register_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/forgot_password_screen.dart';

// Reusable components
import 'package:project_sentry_mobile_app/widgets/common/sentry_logo.dart';
import 'package:project_sentry_mobile_app/widgets/common/custom_button.dart';
import 'package:project_sentry_mobile_app/widgets/common/custom_text_field.dart';
import 'package:project_sentry_mobile_app/widgets/common/profile_avatar.dart';

/// Launches the login screen with all application routes registered.
///
/// This ensures that named-route navigation works correctly
/// during authentication widget testing.
Future<void> launchLoginScreen(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: const LoginScreen(),
      routes: AppRoutes.routes,
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  // ==========================================================
  // GROUP 1: AUTHENTICATION FLOW
  // ==========================================================

  group('Authentication flow', () {
    // TEST 01
    testWidgets(
      'Application launches and displays splash screen',
      (WidgetTester tester) async {
        await tester.pumpWidget(const MyApp());

        expect(
          find.byType(SplashScreen),
          findsOneWidget,
        );

        expect(
          find.byType(SentryLogo),
          findsOneWidget,
        );

        await tester.pump(
          AppConstants.splashDuration,
        );

        await tester.pumpAndSettle();

        expect(
          find.byType(LoginScreen),
          findsOneWidget,
        );

        expect(
          find.text('Welcome back'),
          findsOneWidget,
        );
      },
    );

    // TEST 02
    testWidgets(
      'Login form rejects empty input',
      (WidgetTester tester) async {
        await launchLoginScreen(tester);

        final signIn = find.text('Sign In');

        await tester.ensureVisible(signIn);
        await tester.tap(signIn);
        await tester.pumpAndSettle();

        expect(
          find.text('Email address is required.'),
          findsOneWidget,
        );

        expect(
          find.text('Password is required.'),
          findsOneWidget,
        );
      },
    );

    // TEST 03
    testWidgets(
      'Valid sample input opens main navigation',
      (WidgetTester tester) async {
        await launchLoginScreen(tester);

        final fields = find.byType(TextFormField);

        expect(fields, findsNWidgets(2));

        await tester.enterText(
          fields.at(0),
          'demo@example.com',
        );

        await tester.enterText(
          fields.at(1),
          'Sample123',
        );

        final signIn = find.text('Sign In');

        await tester.ensureVisible(signIn);
        await tester.tap(signIn);

        // Start the simulated authentication process.
        await tester.pump();

        // Wait for the mock authentication delay.
        await tester.pump(
          const Duration(milliseconds: 800),
        );

        await tester.pumpAndSettle();

        // Verify that the main navigation shell is displayed.
        expect(
          find.byType(MainNavigation),
          findsOneWidget,
        );

        // Verify that Chats is the default screen.
        expect(
          find.text('No conversations yet'),
          findsOneWidget,
        );

        // Verify that LoginScreen has been removed.
        expect(
          find.byType(LoginScreen),
          findsNothing,
        );

        // Verify that the previous navigation history
        // has been cleared.
        final mainContext = tester.element(
          find.byType(MainNavigation),
        );

        expect(
          Navigator.of(mainContext).canPop(),
          isFalse,
        );
      },
    );

    // TEST 04
    testWidgets(
      'Login opens registration screen',
      (WidgetTester tester) async {
        await launchLoginScreen(tester);

        final registerButton =
            find.text('Create an Account');

        await tester.ensureVisible(registerButton);
        await tester.tap(registerButton);
        await tester.pumpAndSettle();

        expect(
          find.byType(RegisterScreen),
          findsOneWidget,
        );
      },
    );

    // TEST 05
    testWidgets(
      'Login opens password reset screen',
      (WidgetTester tester) async {
        await launchLoginScreen(tester);

        final resetButton =
            find.text('Forgot password?');

        await tester.ensureVisible(resetButton);
        await tester.tap(resetButton);
        await tester.pumpAndSettle();

        expect(
          find.byType(ForgotPasswordScreen),
          findsOneWidget,
        );
      },
    );
  });

  // ==========================================================
  // GROUP 2: FORM VALIDATORS
  // ==========================================================

  group('Form validators', () {
    // TEST 06
    test('Email validation works', () {
      expect(
        Validators.email('demo@example.com'),
        isNull,
      );

      expect(
        Validators.email('invalid-email'),
        isNotNull,
      );

      expect(
        Validators.email(''),
        isNotNull,
      );
    });

    // TEST 07
    test('Password validation works', () {
      expect(
        Validators.password('Sample123'),
        isNull,
      );

      expect(
        Validators.password('123'),
        isNotNull,
      );

      expect(
        Validators.password(''),
        isNotNull,
      );
    });

    // TEST 08
    test('Password confirmation works', () {
      expect(
        Validators.confirmPassword(
          'Sample123',
          'Sample123',
        ),
        isNull,
      );

      expect(
        Validators.confirmPassword(
          'Sample456',
          'Sample123',
        ),
        isNotNull,
      );

      expect(
        Validators.confirmPassword(
          '',
          'Sample123',
        ),
        isNotNull,
      );
    });
  });

  // ==========================================================
  // GROUP 3: REUSABLE UI COMPONENTS
  // ==========================================================

  group('Reusable components', () {
    // TEST 09
    testWidgets(
      'Custom button responds to a tap',
      (WidgetTester tester) async {
        bool wasPressed = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CustomButton(
                label: 'Test Button',
                onPressed: () {
                  wasPressed = true;
                },
              ),
            ),
          ),
        );

        await tester.tap(
          find.text('Test Button'),
        );

        expect(wasPressed, isTrue);
      },
    );

    // TEST 10
    testWidgets(
      'Loading button prevents interaction',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CustomButton(
                label: 'Sign In',
                isLoading: true,
                onPressed: () {},
              ),
            ),
          ),
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
        );

        final button = tester.widget<FilledButton>(
          find.byType(FilledButton),
        );

        expect(
          button.onPressed,
          isNull,
        );
      },
    );

    // TEST 11
    testWidgets(
      'Password visibility can be toggled',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: CustomTextField(
                label: 'Password',
                isPassword: true,
              ),
            ),
          ),
        );

        var field = tester.widget<EditableText>(
          find.byType(EditableText),
        );

        // Password is initially hidden.
        expect(
          field.obscureText,
          isTrue,
        );

        // Display the password.
        await tester.tap(
          find.byTooltip('Show password'),
        );

        await tester.pump();

        field = tester.widget<EditableText>(
          find.byType(EditableText),
        );

        expect(
          field.obscureText,
          isFalse,
        );

        // Hide the password again.
        await tester.tap(
          find.byTooltip('Hide password'),
        );

        await tester.pump();

        field = tester.widget<EditableText>(
          find.byType(EditableText),
        );

        expect(
          field.obscureText,
          isTrue,
        );
      },
    );

    // TEST 12
    testWidgets(
      'Profile avatar displays user initials',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: ProfileAvatar(
                name: 'Aisyah Rahman',
              ),
            ),
          ),
        );

        expect(
          find.text('AR'),
          findsOneWidget,
        );
      },
    );
  });
}
