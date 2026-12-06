import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/risk_level.dart';
import 'package:project_sentry_mobile_app/models/risk_assessment.dart';

import 'package:project_sentry_mobile_app/widgets/security/risk_status_indicator.dart';
import 'package:project_sentry_mobile_app/widgets/security/security_warning_banner.dart';
import 'package:project_sentry_mobile_app/widgets/security/risk_signal_tile.dart';

import 'package:project_sentry_mobile_app/screens/security/risk_details_screen.dart';

RiskAssessment createAssessment(
  RiskLevel level, {
  double? score,
  bool isSimulated = true,
  List<RiskSignal> signals = const [],
}) {
  return RiskAssessment(
    userId: 'user_004',
    level: level,
    riskScore: score,
    assessedAt: DateTime(2026, 12, 7, 10, 30),
    isSimulated: isSimulated,
    signals: signals,
  );
}

Future<void> launchWidget(
  WidgetTester tester,
  Widget widget, {
  bool darkMode = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: darkMode ? ThemeData.dark() : ThemeData.light(),

      home: Scaffold(body: widget),
    ),
  );

  await tester.pumpAndSettle();
}

Future<void> launchDetails(
  WidgetTester tester,
  RiskAssessment assessment,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: RiskDetailsScreen(
        contactName: 'Farah Mahmood',
        assessment: assessment,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  // ==========================================
  // GROUP 1: RISK STATUS INDICATOR
  // ==========================================

  group('Risk status indicator', () {
    // TEST 01
    testWidgets('Hides low risk by default', (tester) async {
      await launchWidget(
        tester,
        const RiskStatusIndicator(level: RiskLevel.low),
      );

      expect(find.text('LOW'), findsNothing);
    });

    // TEST 02
    testWidgets('Displays low risk when explicitly enabled', (tester) async {
      await launchWidget(
        tester,
        const RiskStatusIndicator(level: RiskLevel.low, showLow: true),
      );

      expect(find.text('LOW'), findsOneWidget);
    });

    // TEST 03
    testWidgets('Displays medium risk', (tester) async {
      await launchWidget(
        tester,
        const RiskStatusIndicator(level: RiskLevel.medium),
      );

      expect(find.text('MEDIUM'), findsOneWidget);
    });

    // TEST 04
    testWidgets('Displays high risk', (tester) async {
      await launchWidget(
        tester,
        const RiskStatusIndicator(level: RiskLevel.high),
      );

      expect(find.text('HIGH'), findsOneWidget);
    });

    // TEST 05
    testWidgets('Distinguishes unavailable risk assessment', (tester) async {
      await launchWidget(
        tester,
        const RiskStatusIndicator(level: null, showUnknown: true),
      );

      expect(find.text('UNASSESSED'), findsOneWidget);

      expect(find.text('LOW'), findsNothing);
    });
  });

  // ==========================================
  // GROUP 2: SECURITY WARNING BANNER
  // ==========================================

  group('Security warning banner', () {
    final banner = find.byKey(const Key('security_warning_banner'));

    // TEST 06
    testWidgets('Does not display warning for low risk', (tester) async {
      await launchWidget(
        tester,
        SecurityWarningBanner(
          assessment: createAssessment(RiskLevel.low),
          onViewDetails: () {},
        ),
      );

      expect(banner, findsNothing);
    });

    // TEST 07
    testWidgets('Does not display warning without assessment', (tester) async {
      await launchWidget(
        tester,
        SecurityWarningBanner(assessment: null, onViewDetails: () {}),
      );

      expect(banner, findsNothing);
    });

    // TEST 08
    testWidgets('Displays medium risk warning', (tester) async {
      await launchWidget(
        tester,
        SecurityWarningBanner(
          assessment: createAssessment(RiskLevel.medium),
          onViewDetails: () {},
        ),
      );

      expect(banner, findsOneWidget);

      expect(find.text('MEDIUM — Unusual activity'), findsOneWidget);
    });

    // TEST 09
    testWidgets('Displays high risk warning', (tester) async {
      await launchWidget(
        tester,
        SecurityWarningBanner(
          assessment: createAssessment(RiskLevel.high),
          onViewDetails: () {},
        ),
      );

      expect(banner, findsOneWidget);

      expect(find.text('HIGH — Potential account compromise'), findsOneWidget);
    });

    // TEST 10
    testWidgets('Labels simulated assessments', (tester) async {
      await launchWidget(
        tester,
        SecurityWarningBanner(
          assessment: createAssessment(RiskLevel.high),
          onViewDetails: () {},
        ),
      );

      expect(find.text('Simulated'), findsOneWidget);
    });

    // TEST 11
    testWidgets('View details invokes callback', (tester) async {
      bool opened = false;

      await launchWidget(
        tester,
        SecurityWarningBanner(
          assessment: createAssessment(RiskLevel.medium),

          onViewDetails: () {
            opened = true;
          },
        ),
      );

      await tester.tap(find.byKey(const Key('view_risk_details_button')));

      await tester.pump();

      expect(opened, isTrue);
    });

    // TEST 12
    testWidgets('High risk warning renders in dark mode', (tester) async {
      await launchWidget(
        tester,
        SecurityWarningBanner(
          assessment: createAssessment(RiskLevel.high),
          onViewDetails: () {},
        ),
        darkMode: true,
      );

      expect(banner, findsOneWidget);

      expect(tester.takeException(), isNull);
    });
  });

  // ==========================================
  // GROUP 3: BEHAVIOURAL INDICATORS
  // ==========================================

  group('Risk signal tile', () {
    // TEST 13
    testWidgets('Displays behavioural indicator details', (tester) async {
      await launchWidget(
        tester,
        const RiskSignalTile(signal: RiskSignal.unfamiliarDevice),
      );

      expect(find.text('Unfamiliar device'), findsOneWidget);

      expect(
        find.text(RiskSignal.unfamiliarDevice.description),
        findsOneWidget,
      );
    });
  });

  // ==========================================
  // GROUP 4: RISK DETAILS SCREEN
  // ==========================================

  group('Risk details screen', () {
    // TEST 14
    testWidgets('Displays account name and risk score', (tester) async {
      await launchDetails(
        tester,
        createAssessment(RiskLevel.high, score: 0.92),
      );

      expect(find.text('Risk details'), findsOneWidget);

      expect(find.text('Farah Mahmood'), findsOneWidget);

      expect(find.text('HIGH'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('0.92'),
        150,
        scrollable: find.byType(Scrollable),
      );

      expect(find.text('0.92'), findsOneWidget);
    });

    // TEST 15
    testWidgets('Handles unavailable risk score', (tester) async {
      await launchDetails(tester, createAssessment(RiskLevel.medium));

      await tester.scrollUntilVisible(
        find.text('Score unavailable'),
        150,
        scrollable: find.byType(Scrollable),
      );

      expect(find.text('Score unavailable'), findsOneWidget);
    });

    // TEST 16
    testWidgets('Discloses prototype simulation', (tester) async {
      await launchDetails(
        tester,
        createAssessment(
          RiskLevel.high,
          score: 0.92,

          signals: const [
            RiskSignal.unfamiliarDevice,
            RiskSignal.unusualMessagingRate,
          ],
        ),
      );

      await tester.scrollUntilVisible(
        find.text('Prototype simulation'),
        200,
        scrollable: find.byType(Scrollable),
      );

      expect(find.text('Prototype simulation'), findsOneWidget);

      expect(
        find.text(
          'This assessment uses simulated '
          'behavioural indicators. It was not '
          'generated by the SENTRY ML engine.',
        ),
        findsOneWidget,
      );
    });
  });
}
