import '../models/risk_assessment.dart';
import '../models/risk_level.dart';

class MockRiskAssessments {
  MockRiskAssessments._();

  static List<RiskAssessment> generate() {
    final now = DateTime.now();

    return [
      RiskAssessment(
        userId: 'user_002',
        level: RiskLevel.low,
        riskScore: 0.12,
        assessedAt: now,
      ),

      RiskAssessment(
        userId: 'user_003',
        level: RiskLevel.medium,
        riskScore: 0.58,
        assessedAt: now,
        signals: const [RiskSignal.unfamiliarDevice],
      ),

      RiskAssessment(
        userId: 'user_004',
        level: RiskLevel.high,
        riskScore: 0.92,
        assessedAt: now,
        signals: const [
          RiskSignal.unfamiliarDevice,
          RiskSignal.unusualMessagingRate,
          RiskSignal.unusualRecipientPattern,
        ],
      ),

      RiskAssessment(
        userId: 'user_005',
        level: RiskLevel.low,
        riskScore: 0.18,
        assessedAt: now,
      ),

      RiskAssessment(
        userId: 'user_006',
        level: RiskLevel.low,
        riskScore: 0.09,
        assessedAt: now,
      ),
    ];
  }
}
