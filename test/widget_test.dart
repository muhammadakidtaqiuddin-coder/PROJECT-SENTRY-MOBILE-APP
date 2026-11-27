
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/main.dart';
import 'package:project_sentry_mobile_app/core/constants/app_constants.dart';
import 'package:project_sentry_mobile_app/core/utils/validators.dart';

import 'package:project_sentry_mobile_app/screens/auth/splash_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/login_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/register_screen.dart';
import 'package:project_sentry_mobile_app/screens/auth/forgot_password_screen.dart';
import 'package:project_sentry_mobile_app/screens/dev/mock_home_screen.dart';

import 'package:project_sentry_mobile_app/widgets/common/sentry_logo.dart';
import 'package:project_sentry_mobile_app/widgets/common/custom_button.dart';
import 'package:project_sentry_mobile_app/widgets/common/custom_text_field.dart';
import 'package:project_sentry_mobile_app/widgets/common/profile_avatar.dart';

void main() {
  group('Authentication flow', () {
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

    testWidgets(
      'Login form rejects empty input',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: LoginScreen(),
          ),
        );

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

    testWidgets(
      'Valid sample input opens mock home',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: LoginScreen(),
          ),
        );

        final fields = find.byType(TextFormField);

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

        await tester.pump();

        await tester.pump(
          const Duration(milliseconds: 800),
        );

        await tester.pumpAndSettle();

        expect(
          find.byType(MockHomeScreen),
          findsOneWidget,
        );

        expect(
          find.text('Mock sign-in successful.'),
          findsOneWidget,
        );

        await tester.tap(find.text('Log Out'));
        await tester.pumpAndSettle();

        expect(
          find.byType(LoginScreen),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Login opens registration screen',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: LoginScreen(),
          ),
        );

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

    testWidgets(
      'Login opens password reset screen',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: LoginScreen(),
          ),
        );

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

  group('Form validators', () {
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

    test('Password validation works', () {
      expect(
        Validators.password('Sample123'),
        isNull,
      );

      expect(
        Validators.password('123'),
        isNotNull,
      );
    });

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
    });
  });

  group('Reusable components', () {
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

        expect(button.onPressed, isNull);
      },
    );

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

        expect(field.obscureText, isTrue);

        await tester.tap(
          find.byTooltip('Show password'),
        );

        await tester.pump();

        field = tester.widget<EditableText>(
          find.byType(EditableText),
        );

        expect(field.obscureText, isFalse);
      },
    );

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
