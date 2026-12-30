import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../models/messaging_result.dart';
import 'conversation_initializer.dart';
import 'conversation_service.dart';

/// Confirmed records and an optional persistence-layer continuation.
typedef ConversationReadBatch = ({
  List<Conversation> conversations,
  Object? nextAnchor,
});

/// Identifies an authenticated account session.
typedef _ReadSession = ({String uid, int generation});

/// Injectable persistence boundary for conversation retrieval
/// and real-time observation.
abstract interface class ConversationReadGateway {
  Future<Conversation?> readConversation({required String conversationId});

  Future<ConversationReadBatch> readPage({required String uid, Object? after});

  Stream<ConversationReadBatch> watchPages({required String uid});
}

/// Cloud Firestore implementation of confirmed conversation
/// retrieval, pagination and observation.
final class FirebaseConversationReadGateway implements ConversationReadGateway {
  FirebaseConversationReadGateway(this._firestore);

  final FirebaseFirestore _firestore;

  static const GetOptions _serverOptions = GetOptions(source: Source.server);

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('conversations');

  // ==========================================
  // DOCUMENT VALIDATION
  // ==========================================

  Conversation _parse(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const ConversationOperationException('unavailable');
    }

    final data = snapshot.data();

    if (data == null) {
      throw const ConversationOperationException('invalid-conversation-data');
    }

    try {
      return Conversation.fromFirestore(id: snapshot.id, data: data);
    } on FormatException {
      throw const ConversationOperationException('invalid-conversation-data');
    }
  }

  // ==========================================
  // DIRECT CONVERSATION RETRIEVAL
  // ==========================================

  @override
  Future<Conversation?> readConversation({
    required String conversationId,
  }) async {
    final snapshot = await _collection.doc(conversationId).get(_serverOptions);

    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const ConversationOperationException('unavailable');
    }

    if (!snapshot.exists) {
      return null;
    }

    return _parse(snapshot);
  }

  // ==========================================
  // SHARED CONVERSATION QUERY
  // ==========================================

  /// Shared membership-constrained query for retrieval,
  /// pagination and real-time observation.
  ///
  /// Firestore implicitly applies document identifier ordering
  /// using the direction of the final explicit ordering field.
  ///
  /// Avoid explicitly ordering by FieldPath.documentId because
  /// startAfterDocument supplies document identity ordering
  /// through its snapshot cursor implementation.
  Query<Map<String, dynamic>> _pageQuery(String uid) {
    return _collection
        .where('participantUids', arrayContains: uid)
        .orderBy('updatedAt', descending: true)
        .limit(ConversationService.pageSize);
  }

  // ==========================================
  // SNAPSHOT CONFIRMATION
  // ==========================================

  /// Determines whether the query snapshot and all contained
  /// documents represent confirmed server state.
  bool _isConfirmed(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return !snapshot.metadata.isFromCache &&
        !snapshot.metadata.hasPendingWrites &&
        snapshot.docs.every(
          (document) =>
              !document.metadata.isFromCache &&
              !document.metadata.hasPendingWrites,
        );
  }

  /// Converts a confirmed Firestore query snapshot into
  /// a validated persistence-layer conversation batch.
  ConversationReadBatch _parseBatch(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    if (!_isConfirmed(snapshot)) {
      throw const ConversationOperationException('unavailable');
    }

    final conversations = [
      for (final document in snapshot.docs) _parse(document),
    ];

    final isFullPage = snapshot.docs.length == ConversationService.pageSize;

    return (
      conversations: conversations,
      nextAnchor: isFullPage ? snapshot.docs.last : null,
    );
  }

  // ==========================================
  // CONVERSATION PAGINATION
  // ==========================================

  @override
  Future<ConversationReadBatch> readPage({
    required String uid,
    Object? after,
  }) async {
    var query = _pageQuery(uid);

    if (after != null) {
      if (after is! DocumentSnapshot<Map<String, dynamic>>) {
        throw const ConversationOperationException('invalid-cursor');
      }

      query = query.startAfterDocument(after);
    }

    final snapshot = await query.get(_serverOptions);

    return _parseBatch(snapshot);
  }

  // ==========================================
  // REAL-TIME CONVERSATION OBSERVATION
  // ==========================================

  @override
  Stream<ConversationReadBatch> watchPages({required String uid}) {
    return _pageQuery(uid)
        .snapshots(includeMetadataChanges: true)
        .where(_isConfirmed)
        .map(_parseBatch);
  }
}

/// Internal pagination cursor bound to its issuing reader
/// and authenticated account session.
final class _ReadCursor implements ConversationCursor {
  const _ReadCursor(this.owner, this.session, this.anchor);

  final ConversationReader owner;

  final _ReadSession session;

  final Object anchor;
}

/// Authenticated conversation retrieval, pagination and
/// real-time observation.
///
/// Maintains an authentication generation so that cursors
/// and active observations cannot survive an account
/// transition, including signing out and signing back in
/// using the same Firebase UID.
final class ConversationReader {
  // ==========================================
  // CONSTRUCTION AND DEPENDENCY INJECTION
  // ==========================================

  ConversationReader({
    required this._gateway,
    required this._currentUid,
    required Stream<String?> authChanges,
  }) {
    _observedUid = _currentUid();

    _authSubscription = authChanges.listen(
      _observeUid,
      onError: (Object error, StackTrace stack) {
        _invalidateAuth();
      },
      onDone: _invalidateAuth,
    );
  }

  factory ConversationReader.firebase({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) {
    final firebaseAuth = auth ?? FirebaseAuth.instance;

    return ConversationReader(
      gateway: FirebaseConversationReadGateway(
        firestore ?? FirebaseFirestore.instance,
      ),
      currentUid: () => firebaseAuth.currentUser?.uid,
      authChanges: firebaseAuth.authStateChanges().map((user) => user?.uid),
    );
  }

  // ==========================================
  // SERVICE DEPENDENCIES
  // ==========================================

  final ConversationReadGateway _gateway;

  final String? Function() _currentUid;

  late final StreamSubscription<String?> _authSubscription;

  // ==========================================
  // AUTHENTICATION SESSION STATE
  // ==========================================

  String? _observedUid;

  int _generation = 0;

  bool _authFailed = false;

  bool _closed = false;

  /// Invalidation callbacks belonging to active observations.
  final _watchInvalidators = <void Function()>{};

  // ==========================================
  // SESSION INVALIDATION
  // ==========================================

  void _invalidateWatchers() {
    for (final invalidate in _watchInvalidators.toList()) {
      invalidate();
    }
  }

  void _observeUid(String? uid) {
    if (_observedUid != uid) {
      _observedUid = uid;
      _generation++;

      _invalidateWatchers();
    }
  }

  void _invalidateAuth() {
    _authFailed = true;
    _generation++;

    _invalidateWatchers();
  }

  // ==========================================
  // SESSION CAPTURE AND VALIDATION
  // ==========================================

  _ReadSession _begin() {
    if (_closed || _authFailed) {
      throw const ConversationOperationException('session-changed');
    }

    final uid = _currentUid();

    _observeUid(uid);

    if (uid == null) {
      throw const ConversationOperationException('unauthenticated');
    }

    if (!Conversation.isValidParticipantUid(uid)) {
      throw const ConversationOperationException('identity-not-registered');
    }

    return (uid: uid, generation: _generation);
  }

  bool _isCurrent(_ReadSession session) {
    final uid = _currentUid();

    _observeUid(uid);

    return !_closed &&
        !_authFailed &&
        uid == session.uid &&
        _generation == session.generation;
  }

  // ==========================================
  // ERROR CLASSIFICATION
  // ==========================================

  String _errorCode(Object error) {
    if (error is ConversationOperationException) {
      return error.code;
    }

    if (error is FirebaseException) {
      return error.code;
    }

    if (error is FormatException) {
      return 'invalid-conversation-data';
    }

    return 'unknown';
  }

  // ==========================================
  // GUARDED OPERATION EXECUTION
  // ==========================================

  Future<MessagingResult<T>> _perform<T extends Object>(
    Future<T> Function(_ReadSession) operation,
  ) async {
    _ReadSession? session;

    try {
      session = _begin();

      final result = await operation(session);

      if (!_isCurrent(session)) {
        return MessagingResult<T>.failure('session-changed');
      }

      return MessagingResult<T>.success(result);
    } catch (error) {
      if (session != null && !_isCurrent(session)) {
        return MessagingResult<T>.failure('session-changed');
      }

      return MessagingResult<T>.failure(_errorCode(error));
    }
  }

  // ==========================================
  // CONVERSATION MEMBERSHIP VALIDATION
  // ==========================================

  void _requireMembership(Conversation conversation, String uid) {
    if (!conversation.containsParticipant(uid)) {
      throw const ConversationOperationException('permission-denied');
    }
  }

  // ==========================================
  // DIRECT CONVERSATION RETRIEVAL
  // ==========================================

  /// Retrieves an authorized conversation using its canonical
  /// document identifier.
  ///
  /// Permission denial is not interpreted as proof that
  /// the requested conversation does not exist.
  Future<MessagingResult<Conversation>> getConversation({
    required String conversationId,
  }) {
    return _perform<Conversation>((session) async {
      if (!Message.isValidConversationId(conversationId)) {
        throw const ConversationOperationException('invalid-conversation-id');
      }

      final conversation = await _gateway.readConversation(
        conversationId: conversationId,
      );

      if (conversation == null) {
        throw const ConversationOperationException('not-found');
      }

      if (conversation.id != conversationId) {
        throw const ConversationOperationException('invalid-conversation-data');
      }

      _requireMembership(conversation, session.uid);

      return conversation;
    });
  }

  // ==========================================
  // CONVERSATION PAGE VALIDATION
  // ==========================================

  /// Validates page size, membership, document uniqueness
  /// and deterministic conversation ordering.
  ConversationPage _buildPage(
    ConversationReadBatch batch,
    _ReadSession session,
  ) {
    final conversations = batch.conversations;

    final anchor = batch.nextAnchor;

    final fullPage = conversations.length == ConversationService.pageSize;

    if (conversations.length > ConversationService.pageSize ||
        fullPage != (anchor != null)) {
      throw const ConversationOperationException('invalid-conversation-data');
    }

    final identifiers = <String>{};

    Conversation? previous;

    for (final conversation in conversations) {
      _requireMembership(conversation, session.uid);

      if (!identifiers.add(conversation.id)) {
        throw const ConversationOperationException('invalid-conversation-data');
      }

      if (previous != null) {
        final timeOrder = previous.updatedAt.compareTo(conversation.updatedAt);

        final invalidOrder =
            timeOrder < 0 ||
            (timeOrder == 0 && previous.id.compareTo(conversation.id) < 0);

        if (invalidOrder) {
          throw const ConversationOperationException(
            'invalid-conversation-data',
          );
        }
      }

      previous = conversation;
    }

    return ConversationPage(
      conversations: conversations,
      nextCursor: anchor == null ? null : _ReadCursor(this, session, anchor),
    );
  }

  // ==========================================
  // CONVERSATION LIST RETRIEVAL
  // ==========================================

  /// Retrieves a bounded conversation page.
  ///
  /// Only pagination cursors issued by this reader during
  /// the current authentication session are accepted.
  Future<MessagingResult<ConversationPage>> listConversations({
    ConversationCursor? after,
  }) {
    return _perform<ConversationPage>((session) async {
      Object? anchor;

      if (after != null) {
        if (after is! _ReadCursor ||
            !identical(after.owner, this) ||
            after.session != session) {
          throw const ConversationOperationException('invalid-cursor');
        }

        anchor = after.anchor;
      }

      final batch = await _gateway.readPage(uid: session.uid, after: anchor);

      return _buildPage(batch, session);
    });
  }

  // ==========================================
  // REAL-TIME CONVERSATION OBSERVATION
  // ==========================================

  /// Observes the latest confirmed conversation window.
  ///
  /// Each invocation creates an independent subscription bound
  /// to the authentication session active at subscription time.
  ///
  /// Active subscriptions terminate when authentication changes,
  /// the reader closes or the persistence layer reports an error.
  Stream<MessagingResult<ConversationPage>> watchConversations() {
    final output = StreamController<MessagingResult<ConversationPage>>();

    StreamSubscription<ConversationReadBatch>? subscription;

    _ReadSession? session;

    Future<void>? cancellation;

    var ended = false;

    late void Function() invalidate;

    // ------------------------------------------
    // UPSTREAM SUBSCRIPTION CANCELLATION
    // ------------------------------------------

    Future<void> cancelSource() async {
      try {
        await subscription?.cancel();
      } catch (_) {
        // Do not expose backend cancellation details.
      }
    }

    // ------------------------------------------
    // OBSERVATION TERMINATION
    // ------------------------------------------

    Future<void> stop() {
      ended = true;

      _watchInvalidators.remove(invalidate);

      return cancellation ??= cancelSource();
    }

    void finish(String code) {
      if (ended) {
        return;
      }

      unawaited(stop());

      output.add(MessagingResult<ConversationPage>.failure(code));

      unawaited(output.close());
    }

    // ------------------------------------------
    // AUTHENTICATION INVALIDATION CALLBACK
    // ------------------------------------------

    invalidate = () {
      finish('session-changed');
    };

    // ------------------------------------------
    // OBSERVATION SUBSCRIPTION
    // ------------------------------------------

    output.onListen = () {
      try {
        final activeSession = _begin();

        session = activeSession;

        _watchInvalidators.add(invalidate);

        subscription = _gateway
            .watchPages(uid: activeSession.uid)
            .listen(
              (batch) {
                if (ended) {
                  return;
                }

                if (!_isCurrent(activeSession)) {
                  finish('session-changed');
                  return;
                }

                try {
                  final page = _buildPage(batch, activeSession);

                  if (!_isCurrent(activeSession) || ended) {
                    finish('session-changed');
                    return;
                  }

                  output.add(MessagingResult<ConversationPage>.success(page));
                } catch (error) {
                  finish(
                    _isCurrent(activeSession)
                        ? _errorCode(error)
                        : 'session-changed',
                  );
                }
              },
              onError: (Object error, StackTrace stack) {
                finish(
                  _isCurrent(activeSession)
                      ? _errorCode(error)
                      : 'session-changed',
                );
              },
              onDone: () {
                finish(
                  _isCurrent(activeSession) ? 'unavailable' : 'session-changed',
                );
              },
            );
      } catch (error) {
        finish(_errorCode(error));
      }
    };

    // ------------------------------------------
    // CONSUMER CANCELLATION
    // ------------------------------------------

    output.onCancel = stop;

    // ------------------------------------------
    // FINAL SESSION VERIFICATION
    // ------------------------------------------

    // Revalidate queued successful events before forwarding them.
    //
    // Session failures must still be delivered to the consumer.
    return output.stream.where((result) {
      if (result.isFailure) {
        return true;
      }

      final activeSession = session;

      return activeSession != null && _isCurrent(activeSession);
    });
  }

  // ==========================================
  // SERVICE LIFECYCLE MANAGEMENT
  // ==========================================

  /// Invalidates outstanding operations, terminates active
  /// observations and releases the authentication subscription.
  Future<void> close() async {
    if (_closed) {
      return;
    }

    _closed = true;

    _generation++;

    _invalidateWatchers();

    await _authSubscription.cancel();
  }
}
