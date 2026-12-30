import 'package:cloud_firestore/cloud_firestore.dart';

import 'conversation.dart';

/// Immutable representation of a persisted Firebase message.
///
/// This model is separate from the existing simulated MessageModel.
///
/// Authentication, conversation membership authorization and
/// server-authoritative persistence remain the responsibility
/// of Firebase Authentication, Firestore rules and the service layer.
final class Message {
  // ==========================================
  // VALIDATED CONSTRUCTION
  // ==========================================

  factory Message({
    required String id,
    required String conversationId,
    required String senderUid,
    required String text,
    required String type,
    required DateTime createdAt,
  }) {
    if (!Conversation.isValidMessageId(id)) {
      throw const FormatException('Invalid message document identifier.');
    }

    if (!isValidConversationId(conversationId)) {
      throw const FormatException('Invalid parent conversation identifier.');
    }

    if (!Conversation.isValidParticipantUid(senderUid)) {
      throw const FormatException('Invalid message sender UID.');
    }

    if (!isValidText(text)) {
      throw const FormatException('Invalid message text.');
    }

    if (!isValidType(type)) {
      throw const FormatException('Unsupported message type.');
    }

    final creationTime = createdAt.toUtc();

    _validateTimestampRange(creationTime);

    return Message._(
      id: id,
      conversationId: conversationId,
      senderUid: senderUid,
      text: text,
      type: type,
      createdAt: creationTime,
    );
  }

  const Message._({
    required this.id,
    required this.conversationId,
    required this.senderUid,
    required this.text,
    required this.type,
    required this.createdAt,
  });

  // ==========================================
  // IMMUTABLE DOMAIN PROPERTIES
  // ==========================================

  final String id;

  final String conversationId;

  final String senderUid;

  final String text;

  final String type;

  final DateTime createdAt;

  // ==========================================
  // DOMAIN CONSTANTS
  // ==========================================

  static const int maxTextLength = 2000;

  static const String textType = 'text';

  // ==========================================
  // STRUCTURAL VALIDATION
  // ==========================================

  /// Validates the canonical parent conversation identifier.
  ///
  /// This does not establish that the conversation exists.
  static bool isValidConversationId(String value) {
    if (value.length != Conversation.conversationIdLength) {
      return false;
    }

    final parts = value.split(Conversation.pairSeparator);

    if (parts.length != Conversation.participantCount) {
      return false;
    }

    try {
      return Conversation.canonicalId(parts[0], parts[1]) == value;
    } on FormatException {
      return false;
    }
  }

  /// Validates message text without modifying its contents.
  ///
  /// Length is measured in Dart UTF-16 code units.
  static bool isValidText(String value) {
    return value.isNotEmpty &&
        value.length <= maxTextLength &&
        value.trim().isNotEmpty;
  }

  /// Only plain-text messages are supported in the FYP1 scope.
  static bool isValidType(String value) {
    return value == textType;
  }

  static void _validateTimestampRange(DateTime value) {
    if (value.year < 1 || value.year > 9999) {
      throw const FormatException('Message timestamp exceeds Firestore range.');
    }
  }

  // ==========================================
  // FIRESTORE CONVERSION
  // ==========================================

  static const Set<String> _firestoreFields = {
    'senderUid',
    'text',
    'type',
    'createdAt',
  };

  static String _readString(Object? value, String field) {
    if (value is! String) {
      throw FormatException('Invalid message field type: $field.');
    }

    return value;
  }

  static DateTime _readTimestamp(Object? value) {
    if (value is! Timestamp) {
      throw const FormatException('Invalid message creation timestamp.');
    }

    if (value.nanoseconds % 1000 != 0) {
      throw const FormatException('Unsupported message timestamp precision.');
    }

    final result = value.toDate().toUtc();

    _validateTimestampRange(result);

    return result;
  }

  /// Constructs a validated message from persisted Firestore data.
  ///
  /// The message ID and parent conversation ID are supplied
  /// separately from the document fields.
  ///
  /// Snapshot confirmation and authorization remain service-layer
  /// responsibilities.
  factory Message.fromFirestore({
    required String id,
    required String conversationId,
    required Map<String, dynamic> data,
  }) {
    if (data.length != _firestoreFields.length ||
        !_firestoreFields.every(data.containsKey)) {
      throw const FormatException('Invalid message document schema.');
    }

    return Message(
      id: id,
      conversationId: conversationId,
      senderUid: _readString(data['senderUid'], 'senderUid'),
      text: _readString(data['text'], 'text'),
      type: _readString(data['type'], 'type'),
      createdAt: _readTimestamp(data['createdAt']),
    );
  }

  /// Serializes an existing message into its persisted representation.
  ///
  /// This method is not a database creation command.
  /// New message writes must use server-authoritative timestamps
  /// and the approved atomic message persistence contract.
  Map<String, dynamic> toFirestore() {
    return {
      'senderUid': senderUid,
      'text': text,
      'type': type,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  // ==========================================
  // SENDER IDENTIFICATION
  // ==========================================

  /// Determines whether the supplied Firebase UID
  /// matches the message sender.
  ///
  /// This is a local identity comparison, not an
  /// authentication or authorization check.
  bool isOutgoing(String currentUserUid) {
    return senderUid == currentUserUid;
  }

  // ==========================================
  // VALUE EQUALITY
  // ==========================================

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Message &&
            other.id == id &&
            other.conversationId == conversationId &&
            other.senderUid == senderUid &&
            other.text == text &&
            other.type == type &&
            other.createdAt.isAtSameMomentAs(createdAt);
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      conversationId,
      senderUid,
      text,
      type,
      createdAt.microsecondsSinceEpoch,
    );
  }
}
