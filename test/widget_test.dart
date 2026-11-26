import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/main.dart';
import 'package:project_sentry_mobile_app/widgets/common/sentry_logo.dart';
import 'package:project_sentry_mobile_app/widgets/common/custom_button.dart';
import 'package:project_sentry_mobile_app/widgets/common/custom_text_field.dart';
import 'package:project_sentry_mobile_app/widgets/common/profile_avatar.dart';

void main() {
  testWidgets('PROJECT SENTRY application launches', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('UI Components'), findsOneWidget);

    expect(find.text('PROJECT SENTRY'), findsOneWidget);

    expect(find.byType(SentryLogo), findsOneWidget);
  });

  testWidgets('Custom button responds to a tap', (WidgetTester tester) async {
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

    await tester.tap(find.text('Test Button'));

    expect(wasPressed, isTrue);
  });

  testWidgets('Loading button prevents repeated presses', (
    WidgetTester tester,
  ) async {
    bool wasPressed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomButton(
            label: 'Sign In',
            isLoading: true,
            onPressed: () {
              wasPressed = true;
            },
          ),
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.text('Please wait...'));

    expect(wasPressed, isFalse);
  });

  testWidgets('Password visibility can be toggled', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CustomTextField(label: 'Password', isPassword: true),
        ),
      ),
    );

    EditableText field = tester.widget<EditableText>(find.byType(EditableText));

    expect(field.obscureText, isTrue);

    await tester.tap(find.byTooltip('Show password'));

    await tester.pump();

    field = tester.widget<EditableText>(find.byType(EditableText));

    expect(field.obscureText, isFalse);
  });

  testWidgets('Profile avatar displays user initials', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ProfileAvatar(name: 'Aisyah Rahman')),
      ),
    );

    expect(find.text('AR'), findsOneWidget);
  });
}
