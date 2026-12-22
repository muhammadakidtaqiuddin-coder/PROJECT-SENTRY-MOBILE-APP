import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/sentry_id_constants.dart';
import 'user_profile.dart';

/// Represents a discoverable PROJECT SENTRY user.
///
/// Directory entries contain only the information required
/// for authenticated, exact SENTRY ID discovery.
///
/// The SENTRY ID is obtained from the Firestore document ID
/// rather than from a stored document field.
class DirectoryUser {
  const DirectoryUser({
    required this.sentryId,
    required this.uid,
    required this.displayName,
    required this.createdAt,
  });

  // ==========================================
  // DIRECTORY PROPERTIES
  // ==========================================

  final String sentryId;
  final String uid;
  final String displayName;
  final DateTime createdAt;

  // ==========================================
  // DIRECTORY VALIDATION
  // ==========================================

  static bool isValidUid(String value) {
    return value.trim().isNotEmpty;
  }

  static bool isValidDisplayName(String value) {
    return UserProfile.isValidDisplayName(value);
  }

  // ==========================================
  // FIRESTORE DESERIALISATION
  // ==========================================

  factory DirectoryUser.fromFirestore({
    required String sentryId,
    required Map<String, dynamic> data,
  }) {
    if (!SentryIdConstants.isValid(sentryId)) {
      throw const FormatException('Invalid directory SENTRY identifier.');
    }

    final uid = data['uid'];
    final displayName = data['displayName'];
    final createdAt = data['createdAt'];

    if (uid is! String || !isValidUid(uid)) {
      throw const FormatException('Invalid directory user UID.');
    }

    if (displayName is! String || !isValidDisplayName(displayName)) {
      throw const FormatException('Invalid directory display name.');
    }

    if (createdAt is! Timestamp) {
      throw const FormatException('Invalid directory creation timestamp.');
    }

    return DirectoryUser(
      sentryId: sentryId,
      uid: uid,
      displayName: displayName.trim(),
      createdAt: createdAt.toDate().toUtc(),
    );
  }

  // ==========================================
  // FIRESTORE SERIALISATION
  // ==========================================

  Map<String, dynamic> toFirestore() {
    if (!SentryIdConstants.isValid(sentryId)) {
      throw const FormatException('Invalid directory SENTRY identifier.');
    }

    if (!isValidUid(uid)) {
      throw const FormatException('Invalid directory user UID.');
    }

    if (!isValidDisplayName(displayName)) {
      throw const FormatException('Invalid directory display name.');
    }

    return {
      'uid': uid,
      'displayName': displayName.trim(),
      'createdAt': Timestamp.fromDate(createdAt.toUtc()),
    };
  }

  // ==========================================
  // VALUE EQUALITY
  // ==========================================

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DirectoryUser &&
            other.sentryId == sentryId &&
            other.uid == uid &&
            other.displayName == displayName &&
            other.createdAt.isAtSameMomentAs(createdAt);
  }

  @override
  int get hashCode {
    return Object.hash(
      sentryId,
      uid,
      displayName,
      createdAt.microsecondsSinceEpoch,
    );
  }
}
