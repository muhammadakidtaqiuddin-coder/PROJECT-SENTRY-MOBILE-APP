import '../core/constants/sentry_id_constants.dart';

/// Immutable representation of a persisted Firebase conversation.
///
/// This model is separate from the existing simulated ConversationModel.
/// Authentication and backend authorization remain the responsibility
/// of Firebase Authentication, Firestore rules and the service layer.
final class Conversation {
  factory Conversation({
    required String id,
    required List<String> participantUids,
    required List<String> participantSentryIds,
    required String createdBy,
    required DateTime createdAt,
    required DateTime updatedAt,
    required String? lastMessageId,
  }) {
    // Defensive copies prevent callers from modifying membership
    // after the conversation has been constructed.
    final uids = List<String>.unmodifiable(participantUids);
    final sentryIds = List<String>.unmodifiable(participantSentryIds);

    _validateParticipants(uids, sentryIds);

    if (sentryIds[0].compareTo(sentryIds[1]) >= 0) {
      throw const FormatException(
        'Participant SENTRY identifiers must be in canonical order.',
      );
    }

    final expectedId = canonicalId(sentryIds[0], sentryIds[1]);

    if (id != expectedId) {
      throw const FormatException('Invalid canonical conversation identifier.');
    }

    if (!uids.contains(createdBy)) {
      throw const FormatException(
        'Conversation creator must be a participant.',
      );
    }

    final creationTime = createdAt.toUtc();
    final activityTime = updatedAt.toUtc();

    if (activityTime.isBefore(creationTime)) {
      throw const FormatException(
        'Conversation activity cannot precede creation.',
      );
    }

    if (lastMessageId == null) {
      if (!activityTime.isAtSameMomentAs(creationTime)) {
        throw const FormatException(
          'Empty conversation must preserve its creation timestamp.',
        );
      }
    } else if (!isValidMessageId(lastMessageId)) {
      throw const FormatException('Invalid latest message identifier.');
    }

    return Conversation._(
      id: id,
      participantUids: uids,
      participantSentryIds: sentryIds,
      createdBy: createdBy,
      createdAt: creationTime,
      updatedAt: activityTime,
      lastMessageId: lastMessageId,
    );
  }

  const Conversation._({
    required this.id,
    required this.participantUids,
    required this.participantSentryIds,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    required this.lastMessageId,
  });

  // ==========================================
  // CONVERSATION PROPERTIES
  // ==========================================

  final String id;

  final List<String> participantUids;
  final List<String> participantSentryIds;

  final String createdBy;

  final DateTime createdAt;
  final DateTime updatedAt;

  final String? lastMessageId;

  static const int participantCount = 2;

  static const int maxUidLength = 128;

  static const int maxMessageIdLength = 128;

  static const int conversationIdLength = SentryIdConstants.totalLength * 2 + 1;

  static const String pairSeparator = '_';

  static final RegExp _messageIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  // ==========================================
  // IDENTIFIER VALIDATION
  // ==========================================

  static bool _isReservedIdentifier(String value) {
    return value.length >= 4 && value.startsWith('__') && value.endsWith('__');
  }

  /// Validates a Firebase UID for use in messaging.
  ///
  /// Identifiers are validated without trimming or changing their value.
  static bool isValidParticipantUid(String value) {
    return value.trim().isNotEmpty &&
        value.length <= maxUidLength &&
        !value.contains('/') &&
        value != '.' &&
        value != '..' &&
        !_isReservedIdentifier(value);
  }

  /// Validates an application-generated message document identifier.
  static bool isValidMessageId(String value) {
    if (value.isEmpty || value.length > maxMessageIdLength) {
      return false;
    }

    final match = _messageIdPattern.firstMatch(value);

    return match != null &&
        match.start == 0 &&
        match.end == value.length &&
        !_isReservedIdentifier(value);
  }

  static void _validateParticipants(List<String> uids, List<String> sentryIds) {
    if (uids.length != participantCount ||
        sentryIds.length != participantCount) {
      throw const FormatException(
        'Conversation must contain exactly two participants.',
      );
    }

    if (!uids.every(isValidParticipantUid)) {
      throw const FormatException('Invalid participant Firebase UID.');
    }

    if (uids[0] == uids[1]) {
      throw const FormatException(
        'Participant Firebase UIDs must be distinct.',
      );
    }

    if (!sentryIds.every(SentryIdConstants.isValid)) {
      throw const FormatException('Invalid participant SENTRY identifier.');
    }

    if (sentryIds[0] == sentryIds[1]) {
      throw const FormatException(
        'Participant SENTRY identifiers must be distinct.',
      );
    }
  }

  // ==========================================
  // CANONICAL CONVERSATION IDENTITY
  // ==========================================

  /// Produces the same canonical identifier regardless of input order.
  static String canonicalId(String firstSentryId, String secondSentryId) {
    if (!SentryIdConstants.isValid(firstSentryId) ||
        !SentryIdConstants.isValid(secondSentryId)) {
      throw const FormatException(
        'Invalid SENTRY identifier in conversation pair.',
      );
    }

    if (firstSentryId == secondSentryId) {
      throw const FormatException(
        'Conversation requires two distinct SENTRY identifiers.',
      );
    }

    if (firstSentryId.compareTo(secondSentryId) < 0) {
      return '$firstSentryId$pairSeparator$secondSentryId';
    }

    return '$secondSentryId$pairSeparator$firstSentryId';
  }

  /// Orders complete participant identity pairs by SENTRY identifier.
  ///
  /// UID ordering must follow the associated SENTRY identifier.
  /// This helper establishes local structural consistency only.
  static ({
    String id,
    List<String> participantUids,
    List<String> participantSentryIds,
  })
  canonicalPair({
    required String firstUid,
    required String firstSentryId,
    required String secondUid,
    required String secondSentryId,
  }) {
    _validateParticipants(
      [firstUid, secondUid],
      [firstSentryId, secondSentryId],
    );

    final firstComesBeforeSecond = firstSentryId.compareTo(secondSentryId) < 0;

    final uids = List<String>.unmodifiable(
      firstComesBeforeSecond ? [firstUid, secondUid] : [secondUid, firstUid],
    );

    final sentryIds = List<String>.unmodifiable(
      firstComesBeforeSecond
          ? [firstSentryId, secondSentryId]
          : [secondSentryId, firstSentryId],
    );

    return (
      id: canonicalId(firstSentryId, secondSentryId),
      participantUids: uids,
      participantSentryIds: sentryIds,
    );
  }

  // Firestore serialization will be introduced in Stage C.
  // Membership utilities and value equality follow in Stage D.
}
