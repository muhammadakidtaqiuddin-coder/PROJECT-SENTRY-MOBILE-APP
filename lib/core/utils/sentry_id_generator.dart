import 'dart:math';

import '../constants/sentry_id_constants.dart';

/// Generates cryptographically secure PROJECT SENTRY identifiers.
///
/// Generated identifiers follow the canonical format enforced by
/// Cloud Firestore security rules.
///
/// Generation alone does not guarantee uniqueness. Permanent
/// allocation must be performed through a Firestore transaction.
class SentryIdGenerator {
  SentryIdGenerator._();

  // ==========================================
  // SECURE RANDOM NUMBER GENERATOR
  // ==========================================

  static final Random _secureRandom = Random.secure();

  // ==========================================
  // IDENTIFIER GENERATION
  // ==========================================

  /// Generates a canonical SENTRY identifier.
  ///
  /// Example: SNT-K7M9-X2P4-R8T6
  static String generate() {
    final segments = List<String>.generate(
      SentryIdConstants.segmentCount,
      (_) => _generateSegment(),
      growable: false,
    );

    return [
      SentryIdConstants.prefix,
      ...segments,
    ].join(SentryIdConstants.separator);
  }

  // ==========================================
  // SEGMENT GENERATION
  // ==========================================

  /// Generates one segment using the approved character alphabet.
  static String _generateSegment() {
    final buffer = StringBuffer();

    for (var index = 0; index < SentryIdConstants.segmentLength; index++) {
      final characterIndex = _secureRandom.nextInt(
        SentryIdConstants.alphabet.length,
      );

      buffer.write(SentryIdConstants.alphabet[characterIndex]);
    }

    return buffer.toString();
  }
}
