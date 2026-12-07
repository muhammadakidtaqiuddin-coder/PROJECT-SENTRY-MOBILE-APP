import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/risk_level.dart';
import 'package:project_sentry_mobile_app/models/risk_assessment.dart';
import 'package:project_sentry_mobile_app/models/simulation_scenario.dart';

import 'package:project_sentry_mobile_app/providers/messaging_controller.dart';
import 'package:project_sentry_mobile_app/providers/security_controller.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

import 'package:project_sentry_mobile_app/screens/settings/scenario_picker_screen.dart';
import 'package:project_sentry_mobile_app/screens/settings/developer_options_screen.dart';

import 'package:project_sentry_mobile_app/widgets/security/risk_status_indicator.dart';

Future<void> revealPickerWidget(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,

    scrollable: find.descendant(
      of: find.byKey(const Key('scenario_picker_list')),

      matching: find.byType(Scrollable),
    ),
  );

  await tester.pumpAndSettle();
}

Future<void> selectScenario(
  WidgetTester tester,
  SimulationScenario scenario,
) async {
  final tile = find.byKey(ValueKey('scenario_${scenario.name}'));

  await revealPickerWidget(tester, tile);

  await tester.tap(tile);

  await tester.pumpAndSettle();
}

Future<void> applyScenario(WidgetTester tester) async {
  final button = find.byKey(const Key('apply_simulation_button'));

  await revealPickerWidget(tester, button);

  await tester.tap(button);

  await tester.pumpAndSettle();
}

Future<void> launchPicker(
  WidgetTester tester,
  MessagingController messaging,
  SecurityController security,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ScenarioPickerScreen(
        messagingController: messaging,
        securityController: security,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  group('Simulation scenario model', () {
    // TEST 01
    test('Normal scenario produces low risk', () {
      final assessment = SimulationScenario.normal.createAssessment(
        userId: 'user_002',
      );

      expect(assessment.level, RiskLevel.low);
      expect(assessment.signals, isEmpty);
      expect(assessment.requiresWarning, isFalse);
    });

    // TEST 02
    test('Login anomaly produces medium risk', () {
      final assessment = SimulationScenario.loginAnomaly.createAssessment(
        userId: 'user_002',
      );

      expect(assessment.level, RiskLevel.medium);

      expect(
        assessment.signals,
        containsAll([RiskSignal.unusualLoginTime, RiskSignal.unfamiliarDevice]),
      );
    });

    // TEST 03
    test('Messaging anomaly produces medium risk', () {
      final assessment = SimulationScenario.messagingAnomaly.createAssessment(
        userId: 'user_002',
      );

      expect(assessment.level, RiskLevel.medium);

      expect(
        assessment.signals,
        containsAll([
          RiskSignal.unusualMessagingRate,
          RiskSignal.unusualRecipientPattern,
        ]),
      );
    });

    // TEST 04
    test('Combined anomalies produce high risk', () {
      final assessment = SimulationScenario.combinedAnomalies.createAssessment(
        userId: 'user_002',
      );

      expect(assessment.level, RiskLevel.high);
      expect(assessment.signals.length, 4);
      expect(assessment.requiresWarning, isTrue);
    });

    // TEST 05
    test('All scenarios are explicitly simulated', () {
      for (final scenario in SimulationScenario.values) {
        final assessment = scenario.createAssessment(userId: 'user_002');

        expect(assessment.isSimulated, isTrue);

        expect(assessment.riskScore, inInclusiveRange(0.0, 1.0));

        expect(assessment.userId, 'user_002');
      }
    });

    // TEST 06
    test('Preserves supplied assessment timestamp', () {
      final timestamp = DateTime(2026, 12, 7, 12);

      final assessment = SimulationScenario.combinedAnomalies.createAssessment(
        userId: 'user_002',
        assessedAt: timestamp,
      );

      expect(assessment.assessedAt, timestamp);
    });
  });

  group('Scenario picker widgets', () {
    late MessagingController messaging;
    late SecurityController security;

    setUp(() {
      messaging = MessagingController();
      security = SecurityController();
    });

    tearDown(() {
      messaging.dispose();
      security.dispose();
    });

    // TEST 07
    testWidgets('Displays simulation disclosure', (tester) async {
      await launchPicker(tester, messaging, security);

      expect(find.text('Scenario Picker'), findsOneWidget);

      expect(find.text('Developer simulation mode'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 08
    testWidgets('Selecting a scenario does not apply it', (tester) async {
      await launchPicker(tester, messaging, security);

      await selectScenario(tester, SimulationScenario.combinedAnomalies);

      expect(security.getRiskLevel('user_002'), RiskLevel.low);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 09
    testWidgets('Applies combined anomaly to target account', (tester) async {
      await launchPicker(tester, messaging, security);

      await selectScenario(tester, SimulationScenario.combinedAnomalies);

      await applyScenario(tester);

      expect(security.getRiskLevel('user_002'), RiskLevel.high);

      expect(security.getAssessment('user_002')?.signals.length, 4);

      expect(security.getRiskLevel('user_003'), RiskLevel.medium);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 10
    testWidgets('Reset restores original mock assessments', (tester) async {
      security.simulateRisk(userId: 'user_002', level: RiskLevel.high);

      await launchPicker(tester, messaging, security);

      final resetButton = find.byKey(const Key('reset_simulation_button'));

      await revealPickerWidget(tester, resetButton);

      await tester.tap(resetButton);

      await tester.pumpAndSettle();

      expect(find.text('Reset simulations?'), findsOneWidget);

      await tester.tap(find.text('Reset'));

      await tester.pumpAndSettle();

      expect(security.getRiskLevel('user_002'), RiskLevel.low);

      expect(security.flaggedAccountCount, 2);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // TEST 11
    testWidgets('Applied assessment indicator reflects state', (tester) async {
      security.simulateRisk(userId: 'user_002', level: RiskLevel.high);

      await launchPicker(tester, messaging, security);

      final indicator = find.byKey(const Key('current_simulation_indicator'));

      await revealPickerWidget(tester, indicator);

      final widget = tester.widget<RiskStatusIndicator>(indicator);

      expect(widget.level, RiskLevel.high);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Developer options navigation', () {
    // TEST 12
    testWidgets('Settings opens Developer Options and Scenario Picker', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: const MainNavigation(), routes: AppRoutes.routes),
      );

      await tester.pumpAndSettle();

      final settingsTab = find.descendant(
        of: find.byType(NavigationBar),

        matching: find.text('Settings'),
      );

      await tester.tap(settingsTab);

      await tester.pumpAndSettle();

      final developerTile = find.byKey(const Key('developer_options_tile'));

      await tester.scrollUntilVisible(
        developerTile,
        200,

        scrollable: find.descendant(
          of: find.byKey(const Key('settings_list')),

          matching: find.byType(Scrollable),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(developerTile);

      await tester.pumpAndSettle();

      expect(find.byType(DeveloperOptionsScreen), findsOneWidget);

      final pickerTile = find.byKey(const Key('open_scenario_picker'));

      await tester.ensureVisible(pickerTile);

      await tester.tap(pickerTile);

      await tester.pumpAndSettle();

      expect(find.byType(ScenarioPickerScreen), findsOneWidget);
    });
  });
}
