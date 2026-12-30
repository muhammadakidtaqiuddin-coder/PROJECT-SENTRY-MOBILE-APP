import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../models/messaging_result.dart';
import 'message_sender.dart';
import 'message_service.dart';

/// Confirmed records returned by the persistence gateway.
typedef MessageReadBatch = ({List<Message> messages, Object? nextAnchor});

typedef _ReadSession = ({String uid, int generation});

/// Injectable persistence boundary for message retrieval
/// and real-time observation.
abstract interface class MessageReadGateway {
  Future<Conversation?> readConversation({required String conversationId});

  Future<Message?> readMessage({
    required String conversationId,
    required String messageId,
  });

  Future<MessageReadBatch> readPage({
    required String conversationId,
    Object? after,
  });

  Stream<MessageReadBatch> watchPages({required String conversationId});
}

/// Firebase-backed confirmed message retrieval.
final class FirebaseMessageReadGateway implements MessageReadGateway {
  FirebaseMessageReadGateway(this._firestore);

  final FirebaseFirestore _firestore;

  late final _documents = FirebaseMessageSendGateway(_firestore);

  static const _serverOptions = GetOptions(source: Source.server);

  CollectionReference<Map<String, dynamic>> _collection(String conversationId) {
    return _firestore
        .collection('conversations')
        .doc(conversationId)
        .collection('messages');
  }

  // ==========================================
  // CONFIRMED DOCUMENT RETRIEVAL
  // ==========================================

  @override
  Future<Conversation?> readConversation({required String conversationId}) {
    return _documents.readConversation(conversationId: conversationId);
  }

  @override
  Future<Message?> readMessage({
    required String conversationId,
    required String messageId,
  }) {
    return _documents.readMessage(
      conversationId: conversationId,
      messageId: messageId,
    );
  }

  // ==========================================
  // SHARED HISTORY QUERY
  // ==========================================

  Query<Map<String, dynamic>> _pageQuery(String conversationId) {
    return _collection(conversationId)
        .orderBy('createdAt', descending: true)
        .limit(MessageService.pageSize);
  }

  bool _isConfirmed(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return !snapshot.metadata.isFromCache &&
        !snapshot.metadata.hasPendingWrites &&
        snapshot.docs.every(
          (document) =>
              !document.metadata.isFromCache &&
              !document.metadata.hasPendingWrites,
        );
  }

  Message _parse(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
    String conversationId,
  ) {
    try {
      return Message.fromFirestore(
        id: document.id,
        conversationId: conversationId,
        data: document.data(),
      );
    } on FormatException {
      throw const MessageOperationException('invalid-message-data');
    }
  }

  MessageReadBatch _parseBatch(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String conversationId,
  ) {
    if (!_isConfirmed(snapshot)) {
      throw const MessageOperationException('unavailable');
    }

    final messages = [
      for (final document in snapshot.docs) _parse(document, conversationId),
    ];

    final isFullPage = snapshot.docs.length == MessageService.pageSize;

    return (
      messages: messages,
      nextAnchor: isFullPage ? snapshot.docs.last : null,
    );
  }

  // ==========================================
  // NATIVE FIRESTORE PAGINATION
  // ==========================================

  @override
  Future<MessageReadBatch> readPage({
    required String conversationId,
    Object? after,
  }) async {
    var query = _pageQuery(conversationId);

    if (after != null) {
      if (after is! DocumentSnapshot<Map<String, dynamic>>) {
        throw const MessageOperationException('invalid-message-cursor');
      }

      if (after.reference.parent.path != _collection(conversationId).path) {
        throw const MessageOperationException('invalid-message-cursor');
      }

      query = query.startAfterDocument(after);
    }

    final snapshot = await query.get(_serverOptions);

    return _parseBatch(snapshot, conversationId);
  }

  // ==========================================
  // CONFIRMED REAL-TIME OBSERVATION
  // ==========================================

  @override
  Stream<MessageReadBatch> watchPages({required String conversationId}) {
    return _pageQuery(conversationId)
        .snapshots(includeMetadataChanges: true)
        .where(_isConfirmed)
        .map((snapshot) => _parseBatch(snapshot, conversationId));
  }
}

/// Internal continuation token.
///
/// Binds a persistence anchor to its reader,
/// conversation and authentication session.
final class _MessageReadCursor implements MessageCursor {
  const _MessageReadCursor({
    required this.owner,
    required this.session,
    required this.conversationId,
    required this.anchor,
    required this.boundary,
  });

  final Object owner;

  final _ReadSession session;

  final String conversationId;

  final Object anchor;

  final Message boundary;
}

/// Coordinates confirmed retrieval, history pagination
/// and real-time message observation.
final class MessageReader {
  MessageReader({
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

  factory MessageReader.firebase({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) {
    final firebaseAuth = auth ?? FirebaseAuth.instance;

    return MessageReader(
      gateway: FirebaseMessageReadGateway(
        firestore ?? FirebaseFirestore.instance,
      ),
      currentUid: () => firebaseAuth.currentUser?.uid,
      authChanges: firebaseAuth.authStateChanges().map((user) => user?.uid),
    );
  }

  final MessageReadGateway _gateway;

  final String? Function() _currentUid;

  final Object _cursorOwner = Object();

  late final StreamSubscription<String?> _authSubscription;

  final _watchInvalidators = <Future<void> Function()>{};

  String? _observedUid;

  int _generation = 0;

  bool _authFailed = false;

  bool _closed = false;

  Future<void>? _closeFuture;

  bool get isClosed => _closed;

  // ==========================================
  // AUTHENTICATION LIFECYCLE
  // ==========================================

  Future<void> _invalidateWatchers() async {
    final callbacks = _watchInvalidators.toList();

    await Future.wait(callbacks.map((callback) => callback()));
  }

  void _observeUid(String? uid) {
    if (_closed || _authFailed) {
      return;
    }

    if (_observedUid != uid) {
      _observedUid = uid;
      _generation++;

      unawaited(_invalidateWatchers());
    }
  }

  void _invalidateAuth() {
    if (_closed || _authFailed) {
      return;
    }

    _authFailed = true;
    _generation++;

    unawaited(_invalidateWatchers());
  }

  _ReadSession _begin() {
    if (_closed || _authFailed) {
      throw const MessageOperationException('session-changed');
    }

    final uid = _currentUid();

    _observeUid(uid);

    if (uid == null) {
      throw const MessageOperationException('unauthenticated');
    }

    if (!Conversation.isValidParticipantUid(uid)) {
      throw const MessageOperationException('identity-not-registered');
    }

    return (uid: uid, generation: _generation);
  }

  bool _isCurrent(_ReadSession session) {
    if (_closed || _authFailed) {
      return false;
    }

    final uid = _currentUid();

    _observeUid(uid);

    return uid == session.uid && _generation == session.generation;
  }

  void _requireCurrent(_ReadSession session) {
    if (!_isCurrent(session)) {
      throw const MessageOperationException('session-changed');
    }
  }

  Future<T> _guarded<T>(
    _ReadSession session,
    Future<T> Function() operation,
  ) async {
    _requireCurrent(session);

    final result = await operation();

    _requireCurrent(session);

    return result;
  }

  // ==========================================
  // TYPED ERROR HANDLING
  // ==========================================

  String _errorCode(Object error) {
    if (error is MessageOperationException) {
      return error.code;
    }

    if (error is FirebaseException) {
      return error.code;
    }

    if (error is FormatException) {
      return 'invalid-message-data';
    }

    return 'unknown';
  }

  Future<MessagingResult<T>> _perform<T extends Object>(
    Future<T> Function(_ReadSession session) operation,
  ) async {
    _ReadSession? started;

    try {
      final session = _begin();

      started = session;

      final result = await operation(session);

      _requireCurrent(session);

      return MessagingResult<T>.success(result);
    } catch (error) {
      if (started != null && !_isCurrent(started)) {
        return MessagingResult<T>.failure('session-changed');
      }

      return MessagingResult<T>.failure(_errorCode(error));
    }
  }

  // ==========================================
  // INPUT AND MEMBERSHIP VALIDATION
  // ==========================================

  void _validateConversationId(String conversationId) {
    if (!Message.isValidConversationId(conversationId)) {
      throw const MessageOperationException('invalid-conversation-id');
    }
  }

  Future<Conversation> _requireConversation(
    _ReadSession session,
    String conversationId,
  ) async {
    final conversation = await _guarded(
      session,
      () => _gateway.readConversation(conversationId: conversationId),
    );

    if (conversation == null) {
      throw const MessageOperationException('not-found');
    }

    if (conversation.id != conversationId) {
      throw const MessageOperationException('invalid-conversation-data');
    }

    if (!conversation.containsParticipant(session.uid)) {
      throw const MessageOperationException('permission-denied');
    }

    return conversation;
  }

  void _validateMessage(Message message, Conversation conversation) {
    if (message.conversationId != conversation.id ||
        !conversation.containsParticipant(message.senderUid)) {
      throw const MessageOperationException('invalid-message-data');
    }
  }

  // ==========================================
  // DIRECT MESSAGE RETRIEVAL
  // ==========================================

  Future<MessagingResult<Message>> getMessage({
    required String conversationId,
    required String messageId,
  }) {
    return _perform<Message>((session) async {
      _validateConversationId(conversationId);

      if (!Conversation.isValidMessageId(messageId)) {
        throw const MessageOperationException('invalid-message-id');
      }

      final conversation = await _requireConversation(session, conversationId);

      final message = await _guarded(
        session,
        () => _gateway.readMessage(
          conversationId: conversationId,
          messageId: messageId,
        ),
      );

      if (message == null) {
        throw const MessageOperationException('message-not-found');
      }

      if (message.id != messageId) {
        throw const MessageOperationException('invalid-message-data');
      }

      _validateMessage(message, conversation);

      return message;
    });
  }

  // ==========================================
  // CURSOR VALIDATION
  // ==========================================

  _MessageReadCursor? _validateCursor({
    required MessageCursor? cursor,
    required _ReadSession session,
    required String conversationId,
  }) {
    if (cursor == null) {
      return null;
    }

    if (cursor is! _MessageReadCursor ||
        !identical(cursor.owner, _cursorOwner) ||
        cursor.session != session ||
        cursor.conversationId != conversationId) {
      throw const MessageOperationException('invalid-message-cursor');
    }

    return cursor;
  }

  bool _isOlderThan(Message message, Message boundary) {
    final timestampOrder = message.createdAt.compareTo(boundary.createdAt);

    return timestampOrder < 0 ||
        (timestampOrder == 0 && message.id.compareTo(boundary.id) < 0);
  }

  // ==========================================
  // CONFIRMED PAGE CONSTRUCTION
  // ==========================================

  MessagePage _buildPage({
    required MessageReadBatch batch,
    required Conversation conversation,
    required _ReadSession session,
    _MessageReadCursor? previous,
  }) {
    final messages = batch.messages;

    final anchor = batch.nextAnchor;

    final isFullPage = messages.length == MessageService.pageSize;

    if (messages.length > MessageService.pageSize ||
        isFullPage != (anchor != null)) {
      throw const MessageOperationException('invalid-message-data');
    }

    for (final message in messages) {
      _validateMessage(message, conversation);

      if (previous != null &&
          (message.id == previous.boundary.id ||
              !_isOlderThan(message, previous.boundary))) {
        throw const MessageOperationException('invalid-message-data');
      }
    }

    final nextCursor = anchor == null
        ? null
        : _MessageReadCursor(
            owner: _cursorOwner,
            session: session,
            conversationId: conversation.id,
            anchor: anchor,
            boundary: messages.last,
          );

    try {
      return MessagePage(
        conversationId: conversation.id,
        messages: messages,
        nextCursor: nextCursor,
      );
    } on ArgumentError {
      throw const MessageOperationException('invalid-message-data');
    }
  }

  // ==========================================
  // PAGINATED MESSAGE HISTORY
  // ==========================================

  Future<MessagingResult<MessagePage>> listMessages({
    required String conversationId,
    MessageCursor? after,
  }) {
    return _perform<MessagePage>((session) async {
      _validateConversationId(conversationId);

      final cursor = _validateCursor(
        cursor: after,
        session: session,
        conversationId: conversationId,
      );

      final conversation = await _requireConversation(session, conversationId);

      final batch = await _guarded(
        session,
        () => _gateway.readPage(
          conversationId: conversationId,
          after: cursor?.anchor,
        ),
      );

      return _buildPage(
        batch: batch,
        conversation: conversation,
        session: session,
        previous: cursor,
      );
    });
  }

  // ==========================================
  // REAL-TIME MESSAGE OBSERVATION
  // ==========================================

  Stream<MessagingResult<MessagePage>> watchMessages({
    required String conversationId,
  }) {
    final output = StreamController<MessagingResult<MessagePage>>();

    StreamSubscription<MessageReadBatch>? upstream;

    _ReadSession? observedSession;

    Future<void>? cancellation;

    Future<void> Function()? invalidator;

    var ended = false;

    Future<void> cancelSource() async {
      try {
        await upstream?.cancel();
      } catch (_) {
        // Cleanup failures must not expose raw
        // persistence exceptions to the consumer.
      }
    }

    Future<void> stop() {
      ended = true;

      final callback = invalidator;

      if (callback != null) {
        _watchInvalidators.remove(callback);
      }

      return cancellation ??= cancelSource();
    }

    void finish(String code) {
      if (ended) {
        return;
      }

      unawaited(stop());

      output.add(MessagingResult<MessagePage>.failure(code));

      unawaited(output.close());
    }

    Future<void> invalidate() {
      finish('session-changed');

      return cancellation ?? Future<void>.value();
    }

    Future<void> start() async {
      try {
        final session = _begin();

        observedSession = session;

        _validateConversationId(conversationId);

        invalidator = invalidate;

        _watchInvalidators.add(invalidate);

        final conversation = await _requireConversation(
          session,
          conversationId,
        );

        if (ended) {
          return;
        }

        _requireCurrent(session);

        upstream = _gateway
            .watchPages(conversationId: conversationId)
            .listen(
              (batch) {
                if (ended) {
                  return;
                }

                try {
                  _requireCurrent(session);

                  final page = _buildPage(
                    batch: batch,
                    conversation: conversation,
                    session: session,
                  );

                  _requireCurrent(session);

                  if (!ended) {
                    output.add(MessagingResult<MessagePage>.success(page));
                  }
                } catch (error) {
                  finish(
                    _isCurrent(session) ? _errorCode(error) : 'session-changed',
                  );
                }
              },
              onError: (Object error, StackTrace stack) {
                finish(
                  _isCurrent(session) ? _errorCode(error) : 'session-changed',
                );
              },
              onDone: () {
                finish(_isCurrent(session) ? 'unavailable' : 'session-changed');
              },
            );
      } catch (error) {
        final session = observedSession;

        finish(
          session != null && !_isCurrent(session)
              ? 'session-changed'
              : _errorCode(error),
        );
      }
    }

    output.onListen = () {
      unawaited(start());
    };

    output.onCancel = stop;

    // Recheck queued successes immediately before
    // delivery to the downstream consumer.
    return output.stream.where((result) {
      if (result.isFailure) {
        return true;
      }

      final session = observedSession;

      return session != null && _isCurrent(session);
    });
  }

  // ==========================================
  // RESOURCE DISPOSAL
  // ==========================================

  Future<void> close() {
    return _closeFuture ??= _shutdown();
  }

  Future<void> _shutdown() async {
    _closed = true;

    _generation++;

    try {
      await _invalidateWatchers();
    } finally {
      await _authSubscription.cancel();
    }
  }
}
