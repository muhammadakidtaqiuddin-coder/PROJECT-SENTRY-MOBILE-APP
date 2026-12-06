import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/risk_level.dart';
import 'package:project_sentry_mobile_app/models/risk_assessment.dart';
import 'package:project_sentry_mobile_app/providers/security_controller.dart';

void main() {
  late SecurityController controller;

  setUp(() {
    controller = SecurityController();
  });

  tearDown(() {
    controller.dispose();
  });

  group('Risk level', () {
    // TEST 01
    test('Displays standard risk labels', () {
      expect(RiskLevel.low.label, 'LOW');
      expect(RiskLevel.medium.label, 'MEDIUM');
      expect(RiskLevel.high.label, 'HIGH');
    });

    // TEST 02
    test('Only elevated risk requires warnings', () {
      expect(RiskLevel.low.requiresWarning, isFalse);

      expect(RiskLevel.medium.requiresWarning, isTrue);

      expect(RiskLevel.high.requiresWarning, isTrue);
    });
  });

  group('Risk assessment', () {
    // TEST 03
    test('Rejects invalid risk scores', () {
      for (final score in [-0.1, 1.1, double.nan, double.infinity]) {
        expect(
          () => RiskAssessment(
            userId: 'user_002',
            level: RiskLevel.high,
            riskScore: score,
            assessedAt: DateTime.now(),
          ),
          throwsArgumentError,
        );
      }
    });

    // TEST 04
    test('Supports assessments without scores', () {
      final assessment = RiskAssessment(
        userId: 'user_002',
        level: RiskLevel.medium,
        assessedAt: DateTime.now(),
      );

      expect(assessment.riskScore, isNull);
    });

    // TEST 05
    test('Rejects empty user identifiers', () {
      expect(
        () => RiskAssessment(
          userId: ' ',
          level: RiskLevel.low,
          assessedAt: DateTime.now(),
        ),
        throwsArgumentError,
      );
    });

    // TEST 06
    test('Assessment signals are immutable', () {
      final signals = [RiskSignal.unfamiliarDevice];

      final assessment = RiskAssessment(
        userId: 'user_002',
        level: RiskLevel.medium,
        assessedAt: DateTime.now(),
        signals: signals,
      );

      signals.clear();

      expect(assessment.signals.length, 1);

      expect(() => assessment.signals.clear(), throwsUnsupportedError);
    });
  });

  group('Security controller', () {
    // TEST 07
    test('Loads five mock assessments', () {
      expect(controller.assessments.length, 5);
    });

    // TEST 08
    test('Loads expected account risk levels', () {
      expect(controller.getRiskLevel('user_002'), RiskLevel.low);

      expect(controller.getRiskLevel('user_003'), RiskLevel.medium);

      expect(controller.getRiskLevel('user_004'), RiskLevel.high);
    });

    // TEST 09
    test('Unknown accounts remain unassessed', () {
      expect(controller.getAssessment('unknown'), isNull);

      expect(controller.getRiskLevel('unknown'), isNull);

      expect(controller.hasWarning('unknown'), isFalse);
    });

    // TEST 10
    test('Counts medium and high risk accounts', () {
      expect(controller.mediumRiskCount, 1);

      expect(controller.highRiskCount, 1);

      expect(controller.flaggedAccountCount, 2);
    });

    // TEST 11
    test('Simulates high risk for a contact', () {
      final result = controller.simulateRisk(
        userId: 'user_002',
        level: RiskLevel.high,
      );

      expect(result, isTrue);

      expect(controller.getRiskLevel('user_002'), RiskLevel.high);

      expect(controller.hasWarning('user_002'), isTrue);

      expect(controller.getAssessment('user_002')?.isSimulated, isTrue);

      expect(controller.highRiskCount, 2);
    });

    // TEST 12
    test('Low risk removes an elevated warning', () {
      controller.simulateRisk(userId: 'user_004', level: RiskLevel.low);

      expect(controller.hasWarning('user_004'), isFalse);

      expect(controller.highRiskCount, 0);
    });

    // TEST 13
    test('Risk updates are account-specific', () {
      controller.simulateRisk(userId: 'user_002', level: RiskLevel.high);

      expect(controller.getRiskLevel('user_003'), RiskLevel.medium);

      expect(controller.getRiskLevel('user_005'), RiskLevel.low);
    });

    // TEST 14
    test('Rejects older risk assessments', () {
      final existing = controller.getAssessment('user_004')!;

      final olderAssessment = RiskAssessment(
        userId: 'user_004',
        level: RiskLevel.low,

        assessedAt: existing.assessedAt.subtract(const Duration(minutes: 10)),
      );

      final accepted = controller.updateAssessment(olderAssessment);

      expect(accepted, isFalse);

      expect(controller.getRiskLevel('user_004'), RiskLevel.high);
    });

    // TEST 15
    test('Accepts a newer risk assessment', () {
      final existing = controller.getAssessment('user_002')!;

      final assessment = RiskAssessment(
        userId: 'user_002',
        level: RiskLevel.medium,
        riskScore: 0.65,

        assessedAt: existing.assessedAt.add(const Duration(seconds: 1)),

        signals: const [RiskSignal.unusualLoginTime],
      );

      expect(controller.updateAssessment(assessment), isTrue);

      expect(controller.getRiskLevel('user_002'), RiskLevel.medium);
    });

    // TEST 16
    test('Notifies listeners after risk updates', () {
      int notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      controller.simulateRisk(userId: 'user_002', level: RiskLevel.high);

      expect(notifications, 1);
    });

    // TEST 17
    test('Resets simulated risk states', () {
      controller.simulateRisk(userId: 'user_002', level: RiskLevel.high);

      controller.resetMockAssessments();

      expect(controller.getRiskLevel('user_002'), RiskLevel.low);

      expect(controller.flaggedAccountCount, 2);
    });

    // TEST 18
    test('Clears an individual assessment', () {
      controller.clearAssessment('user_004');

      expect(controller.getAssessment('user_004'), isNull);

      expect(controller.assessments.length, 4);
    });

    // TEST 19
    test('Clears all assessments', () {
      controller.clearAllAssessments();

      expect(controller.assessments, isEmpty);

      expect(controller.flaggedAccountCount, 0);
    });

    // TEST 20
    test('Supports initialization without mock data', () {
      final emptyController = SecurityController(loadMockData: false);

      addTearDown(emptyController.dispose);

      expect(emptyController.assessments, isEmpty);

      expect(emptyController.getRiskLevel('user_002'), isNull);
    });
  });
}
