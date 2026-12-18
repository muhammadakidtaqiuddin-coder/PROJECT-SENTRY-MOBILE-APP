import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a PROJECT SENTRY user's application profile.
///
/// Authentication identity is managed by Firebase Authentication,
/// while application profile information is stored in Cloud Firestore.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.createdAt,
    required this.updatedAt,
  });

  // ==========================================
  // PROFILE PROPERTIES
  // ==========================================

  final String uid;
  final String displayName;
  final DateTime createdAt;
  final DateTime updatedAt;

  // ==========================================
  // PROFILE CONSTRAINTS
  // ==========================================

  static const int minDisplayNameLength = 2;
  static const int maxDisplayNameLength = 50;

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

    return UserProfile(
      uid: uid,
      displayName: displayName.trim(),
      createdAt: creationDate,
      updatedAt: updateDate,
    );
  }

  // ==========================================
  // FIRESTORE SERIALISATION
  // ==========================================

  Map<String, dynamic> toFirestore() {
    return {
      'displayName': displayName,
      'createdAt': Timestamp.fromDate(createdAt.toUtc()),
      'updatedAt': Timestamp.fromDate(updatedAt.toUtc()),
    };
  }

  // ==========================================
  // IMMUTABLE PROFILE MODIFICATION
  // ==========================================

  UserProfile copyWith({String? displayName, DateTime? updatedAt}) {
    return UserProfile(
      uid: uid,
      displayName: displayName ?? this.displayName,
      createdAt: createdAt,
      updatedAt: updatedAt?.toUtc() ?? this.updatedAt,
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
            other.createdAt.isAtSameMomentAs(createdAt) &&
            other.updatedAt.isAtSameMomentAs(updatedAt);
  }

  @override
  int get hashCode {
    return Object.hash(
      uid,
      displayName,
      createdAt.microsecondsSinceEpoch,
      updatedAt.microsecondsSinceEpoch,
    );
  }
}
