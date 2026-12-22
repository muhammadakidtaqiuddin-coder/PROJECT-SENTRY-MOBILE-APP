import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/sentry_id_constants.dart';

/// Represents a PROJECT SENTRY user's application profile.
///
/// Authentication identity is managed by Firebase Authentication,
/// while application profile information is stored in Cloud Firestore.
///
/// Legacy profiles may not yet have a SENTRY identifier.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.createdAt,
    required this.updatedAt,
    this.sentryId,
  });

  // ==========================================
  // PROFILE PROPERTIES
  // ==========================================

  final String uid;
  final String displayName;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Permanent public discovery identifier.
  ///
  /// Null indicates a legacy profile without an allocated
  /// SENTRY identifier.
  final String? sentryId;

  // ==========================================
  // PROFILE CONSTRAINTS
  // ==========================================

  static const int minDisplayNameLength = 2;
  static const int maxDisplayNameLength = 50;

  // ==========================================
  // IDENTITY STATUS
  // ==========================================

  /// Indicates whether the profile contains a valid SENTRY ID.
  bool get hasSentryId {
    final identifier = sentryId;

    return identifier != null && SentryIdConstants.isValid(identifier);
  }

  /// Indicates whether a legacy profile requires ID allocation.
  bool get requiresSentryIdMigration => sentryId == null;

  // ==========================================
  // DISPLAY NAME VALIDATION
  // ==========================================

  static bool isValidDisplayName(String value) {
    final name = value.trim();

    return name.length >= minDisplayNameLength &&
        name.length <= maxDisplayNameLength;
  }

  // ==========================================
  // FIRESTORE DESERIALISATION
  // ==========================================

  factory UserProfile.fromFirestore({
    required String uid,
    required Map<String, dynamic> data,
  }) {
    if (uid.trim().isEmpty) {
      throw const FormatException('User profile UID cannot be empty.');
    }

    final displayName = data['displayName'];
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];

    if (displayName is! String || !isValidDisplayName(displayName)) {
      throw const FormatException('Invalid user profile display name.');
    }

    if (createdAt is! Timestamp) {
      throw const FormatException('Invalid user profile creation timestamp.');
    }

    if (updatedAt is! Timestamp) {
      throw const FormatException('Invalid user profile update timestamp.');
    }

    // Normalise Firestore timestamps to UTC.
    final creationDate = createdAt.toDate().toUtc();
    final updateDate = updatedAt.toDate().toUtc();

    if (updateDate.isBefore(creationDate)) {
      throw const FormatException(
        'Profile update timestamp cannot precede '
        'the creation timestamp.',
      );
    }

    // Legacy profiles omit the sentryId field entirely.
    String? sentryId;

    if (data.containsKey('sentryId')) {
      final identifier = data['sentryId'];

      if (identifier is! String || !SentryIdConstants.isValid(identifier)) {
        throw const FormatException('Invalid user profile SENTRY identifier.');
      }

      sentryId = identifier;
    }

    return UserProfile(
      uid: uid,
      displayName: displayName.trim(),
      createdAt: creationDate,
      updatedAt: updateDate,
      sentryId: sentryId,
    );
  }

  // ==========================================
  // FIRESTORE SERIALISATION
  // ==========================================

  Map<String, dynamic> toFirestore() {
    final identifier = sentryId;

    if (identifier != null && !SentryIdConstants.isValid(identifier)) {
      throw const FormatException('Invalid user profile SENTRY identifier.');
    }

    return {
      'displayName': displayName,
      'createdAt': Timestamp.fromDate(createdAt.toUtc()),
      'updatedAt': Timestamp.fromDate(updatedAt.toUtc()),
      'sentryId': ?identifier,
    };
  }

  // ==========================================
  // IMMUTABLE PROFILE MODIFICATION
  // ==========================================

  /// Updates editable profile information while preserving
  /// the authentication UID, creation timestamp and SENTRY ID.
  UserProfile copyWith({String? displayName, DateTime? updatedAt}) {
    return UserProfile(
      uid: uid,
      displayName: displayName ?? this.displayName,
      createdAt: createdAt,
      updatedAt: updatedAt?.toUtc() ?? this.updatedAt,
      sentryId: sentryId,
    );
  }

  // ==========================================
  // VALUE EQUALITY
  // ==========================================

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is UserProfile &&
            other.uid == uid &&
            other.displayName == displayName &&
            other.sentryId == sentryId &&
            other.createdAt.isAtSameMomentAs(createdAt) &&
            other.updatedAt.isAtSameMomentAs(updatedAt);
  }

  @override
  int get hashCode {
    return Object.hash(
      uid,
      displayName,
      sentryId,
      createdAt.microsecondsSinceEpoch,
      updatedAt.microsecondsSinceEpoch,
    );
  }
}
