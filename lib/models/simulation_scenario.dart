import 'risk_assessment.dart';
import 'risk_level.dart';

enum SimulationScenario {
  normal,
  loginAnomaly,
  messagingAnomaly,
  combinedAnomalies,
}

extension SimulationScenarioExtension on SimulationScenario {
  String get title {
    switch (this) {
      case SimulationScenario.normal:
        return 'Normal behaviour';

      case SimulationScenario.loginAnomaly:
        return 'Login anomaly';

      case SimulationScenario.messagingAnomaly:
        return 'Messaging anomaly';

      case SimulationScenario.combinedAnomalies:
        return 'Combined anomalies';
    }
  }

  String get description {
    switch (this) {
      case SimulationScenario.normal:
        return 'Simulate baseline account activity '
            'without unusual behavioural indicators.';

      case SimulationScenario.loginAnomaly:
        return 'Simulate unusual login timing '
            'and an unfamiliar device context.';

      case SimulationScenario.messagingAnomaly:
        return 'Simulate unusual messaging frequency '
            'and recipient interaction patterns.';

      case SimulationScenario.combinedAnomalies:
        return 'Simulate both login and messaging '
            'behavioural anomalies.';
    }
  }

  RiskLevel get riskLevel {
    switch (this) {
      case SimulationScenario.normal:
        return RiskLevel.low;

      case SimulationScenario.loginAnomaly:
      case SimulationScenario.messagingAnomaly:
        return RiskLevel.medium;

      case SimulationScenario.combinedAnomalies:
        return RiskLevel.high;
    }
  }

  double get simulatedScore {
    switch (this) {
      case SimulationScenario.normal:
        return 0.12;

      case SimulationScenario.loginAnomaly:
        return 0.58;

      case SimulationScenario.messagingAnomaly:
        return 0.67;

      case SimulationScenario.combinedAnomalies:
        return 0.92;
    }
  }

  List<RiskSignal> get signals {
    switch (this) {
      case SimulationScenario.normal:
        return const [];

      case SimulationScenario.loginAnomaly:
        return const [RiskSignal.unusualLoginTime, RiskSignal.unfamiliarDevice];

      case SimulationScenario.messagingAnomaly:
        return const [
          RiskSignal.unusualMessagingRate,
          RiskSignal.unusualRecipientPattern,
        ];

      case SimulationScenario.combinedAnomalies:
        return const [
          RiskSignal.unusualLoginTime,
          RiskSignal.unfamiliarDevice,
          RiskSignal.unusualMessagingRate,
          RiskSignal.unusualRecipientPattern,
        ];
    }
  }

  RiskAssessment createAssessment({
    required String userId,
    DateTime? assessedAt,
  }) {
    return RiskAssessment(
      userId: userId,
      level: riskLevel,
      riskScore: simulatedScore,
      assessedAt: assessedAt ?? DateTime.now(),
      isSimulated: true,
      signals: signals,
    );
  }
}
