import 'risk_level.dart';

enum RiskSignal {
  unusualLoginTime,
  unfamiliarDevice,
  unusualMessagingRate,
  unusualRecipientPattern,
}

extension RiskSignalExtension on RiskSignal {
  String get label {
    switch (this) {
      case RiskSignal.unusualLoginTime:
        return 'Unusual login time';

      case RiskSignal.unfamiliarDevice:
        return 'Unfamiliar device';

      case RiskSignal.unusualMessagingRate:
        return 'Unusual messaging frequency';

      case RiskSignal.unusualRecipientPattern:
        return 'Unusual recipient pattern';
    }
  }

  String get description {
    switch (this) {
      case RiskSignal.unusualLoginTime:
        return 'Login activity differs from '
            'the account\'s established pattern.';

      case RiskSignal.unfamiliarDevice:
        return 'Activity involves an unfamiliar '
            'device context.';

      case RiskSignal.unusualMessagingRate:
        return 'Messaging frequency differs from '
            'the account\'s established behaviour.';

      case RiskSignal.unusualRecipientPattern:
        return 'Recipient interaction patterns '
            'differ from established behaviour.';
    }
  }
}

class RiskAssessment {
  RiskAssessment({
    required this.userId,
    required this.level,
    required this.assessedAt,
    this.riskScore,
    this.isSimulated = true,
    List<RiskSignal> signals = const [],
  }) : signals = List.unmodifiable(signals) {
    if (userId.trim().isEmpty) {
      throw ArgumentError('User ID cannot be empty.');
    }

    final score = riskScore;

    if (score != null && (!score.isFinite || score < 0 || score > 1)) {
      throw ArgumentError.value(
        score,
        'riskScore',
        'Risk score must be between 0 and 1.',
      );
    }
  }

  final String userId;

  final RiskLevel level;

  final double? riskScore;

  final DateTime assessedAt;

  final bool isSimulated;

  final List<RiskSignal> signals;

  bool get requiresWarning => level.requiresWarning;

  String get sourceLabel =>
      isSimulated ? 'Simulated assessment' : 'SENTRY assessment';

  String get summary {
    switch (level) {
      case RiskLevel.low:
        return 'No elevated risk was identified '
            'in this assessment.';

      case RiskLevel.medium:
        return 'Unusual account behaviour has '
            'been identified. Verify unexpected '
            'requests before responding.';

      case RiskLevel.high:
        return 'This account may be compromised. '
            'Verify the sender independently '
            'before sharing sensitive information '
            'or acting on unexpected requests.';
    }
  }
}
