enum RiskLevel { low, medium, high }

extension RiskLevelExtension on RiskLevel {
  String get label {
    switch (this) {
      case RiskLevel.low:
        return 'LOW';

      case RiskLevel.medium:
        return 'MEDIUM';

      case RiskLevel.high:
        return 'HIGH';
    }
  }

  String get title {
    switch (this) {
      case RiskLevel.low:
        return 'Low assessed risk';

      case RiskLevel.medium:
        return 'Unusual activity';

      case RiskLevel.high:
        return 'Potential account compromise';
    }
  }

  bool get requiresWarning {
    return this == RiskLevel.medium || this == RiskLevel.high;
  }
}
