import 'package:flutter/foundation.dart';

import '../models/risk_level.dart';
import '../models/risk_assessment.dart';

import '../mock/mock_risk_assessments.dart';

class SecurityController extends ChangeNotifier {
  SecurityController({bool loadMockData = true}) {
    if (loadMockData) {
      _loadMockAssessments();
    }
  }

  final Map<String, RiskAssessment> _assessments = {};

  void _loadMockAssessments() {
    _assessments.clear();

    for (final assessment in MockRiskAssessments.generate()) {
      _assessments[assessment.userId] = assessment;
    }
  }

  // ==========================================
  // READ ASSESSMENTS
  // ==========================================

  List<RiskAssessment> get assessments {
    return List.unmodifiable(_assessments.values);
  }

  RiskAssessment? getAssessment(String userId) {
    return _assessments[userId];
  }

  RiskLevel? getRiskLevel(String userId) {
    return getAssessment(userId)?.level;
  }

  bool hasWarning(String userId) {
    return getAssessment(userId)?.requiresWarning ?? false;
  }

  int get mediumRiskCount {
    return _assessments.values
        .where((assessment) => assessment.level == RiskLevel.medium)
        .length;
  }

  int get highRiskCount {
    return _assessments.values
        .where((assessment) => assessment.level == RiskLevel.high)
        .length;
  }

  int get flaggedAccountCount {
    return mediumRiskCount + highRiskCount;
  }

  // ==========================================
  // UPDATE ASSESSMENTS
  // ==========================================

  bool updateAssessment(RiskAssessment assessment) {
    final existing = _assessments[assessment.userId];

    // Prevent an older assessment from
    // overwriting a newer assessment.
    if (existing != null &&
        assessment.assessedAt.isBefore(existing.assessedAt)) {
      return false;
    }

    _assessments[assessment.userId] = assessment;

    notifyListeners();

    return true;
  }

  // ==========================================
  // SIMULATION
  // ==========================================

  bool simulateRisk({required String userId, required RiskLevel level}) {
    late final double score;

    late final List<RiskSignal> signals;

    switch (level) {
      case RiskLevel.low:
        score = 0.12;
        signals = const [];
        break;

      case RiskLevel.medium:
        score = 0.58;
        signals = const [RiskSignal.unfamiliarDevice];
        break;

      case RiskLevel.high:
        score = 0.92;
        signals = const [
          RiskSignal.unfamiliarDevice,
          RiskSignal.unusualMessagingRate,
          RiskSignal.unusualRecipientPattern,
        ];
        break;
    }

    return updateAssessment(
      RiskAssessment(
        userId: userId,
        level: level,
        riskScore: score,
        assessedAt: DateTime.now(),
        isSimulated: true,
        signals: signals,
      ),
    );
  }

  // ==========================================
  // RESET AND CLEAR
  // ==========================================

  void resetMockAssessments() {
    _loadMockAssessments();

    notifyListeners();
  }

  void clearAssessment(String userId) {
    final removed = _assessments.remove(userId);

    if (removed != null) {
      notifyListeners();
    }
  }

  void clearAllAssessments() {
    if (_assessments.isEmpty) {
      return;
    }

    _assessments.clear();

    notifyListeners();
  }
}
