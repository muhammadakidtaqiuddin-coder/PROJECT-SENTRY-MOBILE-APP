import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants/sentry_id_constants.dart';
import '../core/utils/auth_session_guard.dart';
import '../core/utils/committed_read_recovery.dart';
import '../models/contact.dart';
import '../models/conversation.dart';
import '../models/directory_user.dart';
import '../models/messaging_result.dart';
import '../models/user_profile.dart';

/// Canonical identity and positionally aligned participants.
typedef DirectConversationPair = ({
  String id,
  List<String> participantUids,
  List<String> participantSentryIds,
});

/// Controlled internal operation failure.
final class ConversationOperationException implements Exception {
  const ConversationOperationException(this.code);

  final String code;
}

/// Injectable persistence boundary for conversation initialization.
///
/// Firebase security rules remain authoritative. Implementations
/// must return confirmed server data rather than pending local state.
abstract interface class ConversationInitializationGateway {
  Future<UserProfile?> readOwnProfile(String uid);

  Future<DirectoryUser?> readDirectory(String sentryId);

  Future<Contact?> readContact(String ownerUid, String contactUid);

  Future<Conversation?> findConversation({
    required String uid,
    required String conversationId,
  });

  Future<void> createConversation({
    required DirectConversationPair pair,
    required String creatorUid,
  });
}

/// Cloud Firestore implementation of the initialization gateway.
final class FirebaseConversationInitializationGateway
    implements ConversationInitializationGateway {
  FirebaseConversationInitializationGateway(this._firestore);

  final FirebaseFirestore _firestore;

  static const String conversationsCollection = 'conversations';

  static const GetOptions _serverOptions = GetOptions(source: Source.server);

  Future<T?> _readDocument<T extends Object>({
    required DocumentReference<Map<String, dynamic>> reference,
    required T Function(Map<String, dynamic>) parse,
    required String invalidCode,
  }) async {
    final snapshot = await reference.get(_serverOptions);

    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const ConversationOperationException('unavailable');
    }

    if (!snapshot.exists) {
      return null;
    }

    final data = snapshot.data();

    if (data == null) {
      throw ConversationOperationException(invalidCode);
    }

    try {
      return parse(data);
    } on FormatException {
      throw ConversationOperationException(invalidCode);
    }
  }

  @override
  Future<UserProfile?> readOwnProfile(String uid) {
    return _readDocument(
      reference: _firestore.collection('users').doc(uid),
      parse: (data) => UserProfile.fromFirestore(uid: uid, data: data),
      invalidCode: 'invalid-profile-data',
    );
  }

  @override
  Future<DirectoryUser?> readDirectory(String sentryId) {
    return _readDocument(
      reference: _firestore.collection('userDirectory').doc(sentryId),
      parse: (data) =>
          DirectoryUser.fromFirestore(sentryId: sentryId, data: data),
      invalidCode: 'invalid-directory-data',
    );
  }

  @override
  Future<Contact?> readContact(String ownerUid, String contactUid) {
    return _readDocument(
      reference: _firestore
          .collection('users')
          .doc(ownerUid)
          .collection('contacts')
          .doc(contactUid),
      parse: (data) {
        if (data.length != 2 ||
            !data.containsKey('sentryId') ||
            !data.containsKey('addedAt')) {
          throw const FormatException('Invalid contact schema.');
        }

        return Contact.fromFirestore(contactUid: contactUid, data: data);
      },
      invalidCode: 'invalid-contact-data',
    );
  }

  @override
  Future<Conversation?> findConversation({
    required String uid,
    required String conversationId,
  }) async {
    final snapshot = await _firestore
        .collection(conversationsCollection)
        .where('participantUids', arrayContains: uid)
        .orderBy(FieldPath.documentId)
        .startAt([conversationId])
        .limit(1)
        .get(_serverOptions);

    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const ConversationOperationException('unavailable');
    }

    if (snapshot.docs.isEmpty || snapshot.docs.first.id != conversationId) {
      return null;
    }

    final document = snapshot.docs.single;

    if (document.metadata.isFromCache || document.metadata.hasPendingWrites) {
      throw const ConversationOperationException('unavailable');
    }

    try {
      final conversation = Conversation.fromFirestore(
        id: document.id,
        data: document.data(),
      );

      if (!conversation.containsParticipant(uid)) {
        throw const ConversationOperationException('permission-denied');
      }

      return conversation;
    } on FormatException {
      throw const ConversationOperationException('invalid-conversation-data');
    }
  }

  @override
  Future<void> createConversation({
    required DirectConversationPair pair,
    required String creatorUid,
  }) {
    return _firestore.collection(conversationsCollection).doc(pair.id).set({
      'participantUids': pair.participantUids,
      'participantSentryIds': pair.participantSentryIds,
      'createdBy': creatorUid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessageId': null,
    });
  }
}

/// Implements authenticated direct conversation initialization.
///
/// The injectable gateway permits deterministic workflow testing.
/// The Firebase factory supplies actual Firebase dependencies.
final class ConversationInitializer {
  ConversationInitializer({
    required this._gateway,
    required this._currentUid,
    required this._authChanges,
  });

  factory ConversationInitializer.firebase({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) {
    final firebaseAuth = auth ?? FirebaseAuth.instance;

    return ConversationInitializer(
      gateway: FirebaseConversationInitializationGateway(
        firestore ?? FirebaseFirestore.instance,
      ),
      currentUid: () => firebaseAuth.currentUser?.uid,
      authChanges: () =>
          firebaseAuth.authStateChanges().map((user) => user?.uid),
    );
  }

  final ConversationInitializationGateway _gateway;

  final String? Function() _currentUid;

  final Stream<String?> Function() _authChanges;

  MessagingResult<Conversation> _failure(String code) {
    return MessagingResult<Conversation>.failure(code);
  }

  String _errorCode(Object error) {
    if (error is ConversationOperationException) {
      return error.code;
    }

    if (error is FirebaseException) {
      return error.code;
    }

    if (error is CommittedReadSessionChanged) {
      return 'session-changed';
    }

    if (error is CommittedReadUnavailable) {
      return 'committed-refresh-required';
    }

    return 'unknown';
  }

  void _requireSession(AuthSessionGuard guard) {
    if (!guard.isCurrent) {
      throw const ConversationOperationException('session-changed');
    }
  }

  Future<T> _guarded<T>(
    AuthSessionGuard guard,
    Future<T> Function() operation,
  ) async {
    _requireSession(guard);

    final result = await operation();

    _requireSession(guard);

    return result;
  }

  Future<Conversation?> _findConfirmed(
    DirectConversationPair pair,
    AuthSessionGuard guard,
  ) async {
    final conversation = await _guarded(
      guard,
      () => _gateway.findConversation(uid: guard.uid, conversationId: pair.id),
    );

    if (conversation == null) {
      return null;
    }

    if (conversation.id != pair.id ||
        conversation.participantUids[0] != pair.participantUids[0] ||
        conversation.participantUids[1] != pair.participantUids[1] ||
        conversation.participantSentryIds[0] != pair.participantSentryIds[0] ||
        conversation.participantSentryIds[1] != pair.participantSentryIds[1]) {
      throw const ConversationOperationException('identity-mismatch');
    }

    return conversation;
  }

  Future<MessagingResult<Conversation>> _reconcileFailedWrite(
    DirectConversationPair pair,
    AuthSessionGuard guard,
    Object writeError,
  ) async {
    _requireSession(guard);

    final code = _errorCode(writeError);

    try {
      final existing = await _findConfirmed(pair, guard);

      if (existing != null) {
        return MessagingResult<Conversation>.success(existing);
      }
    } catch (_) {
      _requireSession(guard);
    }

    const definitiveFailures = {
      'permission-denied',
      'unauthenticated',
      'invalid-argument',
      'failed-precondition',
      'already-exists',
    };

    return _failure(
      definitiveFailures.contains(code) ? code : 'unknown-commit-outcome',
    );
  }

  Future<MessagingResult<Conversation>> getOrCreateDirectConversation({
    required String sentryId,
  }) async {
    final uid = _currentUid();

    if (uid == null) {
      return _failure('unauthenticated');
    }

    if (!Conversation.isValidParticipantUid(uid)) {
      return _failure('identity-not-registered');
    }

    final targetId = SentryIdConstants.normalize(sentryId);

    if (!SentryIdConstants.isValid(targetId)) {
      return _failure('invalid-sentry-id');
    }

    final guard = AuthSessionGuard(
      uid: uid,
      currentUid: _currentUid,
      changes: _authChanges(),
    );

    try {
      final profile = await _guarded(guard, () => _gateway.readOwnProfile(uid));

      final ownId = profile?.sentryId;

      if (profile == null ||
          ownId == null ||
          !SentryIdConstants.isValid(ownId)) {
        return _failure('identity-not-registered');
      }

      if (profile.uid != uid) {
        return _failure('identity-mismatch');
      }

      if (targetId == ownId) {
        return _failure('self-conversation');
      }

      final peer = await _guarded(
        guard,
        () => _gateway.readDirectory(targetId),
      );

      if (peer == null) {
        return _failure('user-not-found');
      }

      if (peer.sentryId != targetId ||
          peer.uid == uid ||
          !Conversation.isValidParticipantUid(peer.uid)) {
        return _failure('identity-mismatch');
      }

      final pair = Conversation.canonicalPair(
        firstUid: uid,
        firstSentryId: ownId,
        secondUid: peer.uid,
        secondSentryId: targetId,
      );

      final existing = await _findConfirmed(pair, guard);

      // Existing membership does not require a retained contact.
      if (existing != null) {
        return MessagingResult<Conversation>.success(existing);
      }

      // Additional eligibility checks apply to new creation only.
      final ownDirectory = await _guarded(
        guard,
        () => _gateway.readDirectory(ownId),
      );

      if (ownDirectory == null) {
        return _failure('identity-not-registered');
      }

      if (ownDirectory.uid != uid || ownDirectory.sentryId != ownId) {
        return _failure('identity-mismatch');
      }

      final contact = await _guarded(
        guard,
        () => _gateway.readContact(uid, peer.uid),
      );

      if (contact == null) {
        return _failure('contact-required');
      }

      if (!contact.matchesDirectoryUser(peer)) {
        return _failure('identity-mismatch');
      }

      // Attempt exactly one mutation during this invocation.
      //
      // Firestore rules enforce actual contact eligibility,
      // registered identities and immutable existing membership.
      try {
        await _guarded<void>(
          guard,
          () => _gateway.createConversation(pair: pair, creatorUid: uid),
        );
      } catch (error) {
        _requireSession(guard);

        return await _reconcileFailedWrite(pair, guard, error);
      }

      // The write was acknowledged. Retry only confirmation reads.
      try {
        final confirmed = await recoverCommittedRead(
          read: () async {
            final result = await _findConfirmed(pair, guard);

            if (result == null) {
              throw const ConversationOperationException('unavailable');
            }

            return result;
          },
          isCurrent: () => guard.isCurrent,
          isTransient: (error) => isTransientReadCode(_errorCode(error)),
        );

        _requireSession(guard);

        return MessagingResult<Conversation>.success(confirmed);
      } catch (_) {
        _requireSession(guard);

        return _failure('committed-refresh-required');
      }
    } catch (error) {
      if (!guard.isCurrent) {
        return _failure('session-changed');
      }

      return _failure(_errorCode(error));
    } finally {
      await guard.close();
    }
  }
}
