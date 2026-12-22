import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/sentry_id_constants.dart';
import 'directory_user.dart';

/// Represents a saved PROJECT SENTRY contact relationship.
///
/// Contact relationships are unidirectional and belong to
/// the authenticated user's private contacts collection.
///
/// The contact UID is obtained from the Firestore document ID.
class Contact {
  const Contact({
    required this.contactUid,
    required this.sentryId,
    required this.addedAt,
  });

  // ==========================================
  // CONTACT PROPERTIES
  // ==========================================

  final String contactUid;
  final String sentryId;
  final DateTime addedAt;

  // ==========================================
  // FIRESTORE DESERIALISATION
  // ==========================================

  factory Contact.fromFirestore({
    required String contactUid,
    required Map<String, dynamic> data,
  }) {
    if (!DirectoryUser.isValidUid(contactUid)) {
      throw const FormatException('Invalid contact UID.');
    }

    final sentryId = data['sentryId'];
    final addedAt = data['addedAt'];

    if (sentryId is! String || !SentryIdConstants.isValid(sentryId)) {
      throw const FormatException('Invalid contact SENTRY identifier.');
    }

    if (addedAt is! Timestamp) {
      throw const FormatException('Invalid contact creation timestamp.');
    }

    return Contact(
      contactUid: contactUid,
      sentryId: sentryId,
      addedAt: addedAt.toDate().toUtc(),
    );
  }

  // ==========================================
  // FIRESTORE SERIALISATION
  // ==========================================

  /// Serialises an existing contact record.
  ///
  /// New contact creation must use a server timestamp
  /// through the contact service.
  Map<String, dynamic> toFirestore() {
    if (!DirectoryUser.isValidUid(contactUid)) {
      throw const FormatException('Invalid contact UID.');
    }

    if (!SentryIdConstants.isValid(sentryId)) {
      throw const FormatException('Invalid contact SENTRY identifier.');
    }

    return {
      'sentryId': sentryId,
      'addedAt': Timestamp.fromDate(addedAt.toUtc()),
    };
  }

  // ==========================================
  // DIRECTORY IDENTITY MATCHING
  // ==========================================

  /// Checks whether a directory user represents
  /// the same identity as this contact.
  bool matchesDirectoryUser(DirectoryUser user) {
    return contactUid == user.uid && sentryId == user.sentryId;
  }

  // ==========================================
  // VALUE EQUALITY
  // ==========================================

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Contact &&
            other.contactUid == contactUid &&
            other.sentryId == sentryId &&
            other.addedAt.isAtSameMomentAs(addedAt);
  }

  @override
  int get hashCode {
    return Object.hash(contactUid, sentryId, addedAt.microsecondsSinceEpoch);
  }
}
