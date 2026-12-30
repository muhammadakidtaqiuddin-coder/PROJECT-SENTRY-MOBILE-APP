import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/auth_session_guard.dart';
import '../core/utils/committed_read_recovery.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../models/messaging_result.dart';

/// Controlled failure originating from a message operation.
final class MessageOperationException implements Exception {
  const MessageOperationException(this.code);

  final String code;
}

/// Injectable persistence boundary for message sending.
abstract interface class MessageSendGateway {
  Future<Conversation?> readConversation({required String conversationId});

  Future<Message?> readMessage({
    required String conversationId,
    required String messageId,
  });

  Future<void> commitMessage({
    required String conversationId,
    required String messageId,
    required String senderUid,
    required String text,
  });
}

/// Firebase implementation of confirmed message reads
/// and atomic message persistence.
final class FirebaseMessageSendGateway implements MessageSendGateway {
  FirebaseMessageSendGateway(this._firestore);

  final FirebaseFirestore _firestore;

  static const GetOptions _serverOptions = GetOptions(source: Source.server);

  DocumentReference<Map<String, dynamic>> _conversation(String conversationId) {
    return _firestore.collection('conversations').doc(conversationId);
  }

  DocumentReference<Map<String, dynamic>> _message(
    String conversationId,
    String messageId,
  ) {
    return _conversation(conversationId).collection('messages').doc(messageId);
  }

  // ==========================================
  // CONFIRMED PARENT RETRIEVAL
  // ==========================================

  @override
  Future<Conversation?> readConversation({
    required String conversationId,
  }) async {
    final snapshot = await _conversation(conversationId).get(_serverOptions);

    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const MessageOperationException('unavailable');
    }

    if (!snapshot.exists) {
      return null;
    }

    final data = snapshot.data();

    if (data == null) {
      throw const MessageOperationException('invalid-conversation-data');
    }

    try {
      return Conversation.fromFirestore(id: snapshot.id, data: data);
    } on FormatException {
      throw const MessageOperationException('invalid-conversation-data');
    }
  }

  // ==========================================
  // CONFIRMED MESSAGE RETRIEVAL
  // ==========================================

  @override
  Future<Message?> readMessage({
    required String conversationId,
    required String messageId,
  }) async {
    final snapshot = await _message(
      conversationId,
      messageId,
    ).get(_serverOptions);

    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const MessageOperationException('unavailable');
    }

    if (!snapshot.exists) {
      return null;
    }

    final data = snapshot.data();

    if (data == null) {
      throw const MessageOperationException('invalid-message-data');
    }

    try {
      return Message.fromFirestore(
        id: snapshot.id,
        conversationId: conversationId,
        data: data,
      );
    } on FormatException {
      throw const MessageOperationException('invalid-message-data');
    }
  }

  // ==========================================
  // ATOMIC MESSAGE PERSISTENCE
  // ==========================================

  @override
  Future<void> commitMessage({
    required String conversationId,
    required String messageId,
    required String senderUid,
    required String text,
  }) async {
    final parent = _conversation(conversationId);

    final child = _message(conversationId, messageId);

    final batch = _firestore.batch();

    // Firestore rules permit creation only.
    // An existing message cannot be overwritten.
    batch.set(child, {
      'senderUid': senderUid,
      'text': text,
      'type': Message.textType,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Both timestamps are resolved by the server as
    // part of the same atomic commit.
    batch.update(parent, {
      'lastMessageId': messageId,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }
}

/// Coordinates authenticated text message sending.
///
/// Firestore security rules remain authoritative for
/// membership, sender ownership and atomic persistence.
final class MessageSender {
  MessageSender({
    required this._gateway,
    required this._currentUid,
    required this._authChanges,
  });

  factory MessageSender.firebase({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) {
    final firebaseAuth = auth ?? FirebaseAuth.instance;

    return MessageSender(
      gateway: FirebaseMessageSendGateway(
        firestore ?? FirebaseFirestore.instance,
      ),
      currentUid: () => firebaseAuth.currentUser?.uid,
      authChanges: () =>
          firebaseAuth.authStateChanges().map((user) => user?.uid),
    );
  }

  final MessageSendGateway _gateway;

  final String? Function() _currentUid;

  final Stream<String?> Function() _authChanges;

  // ==========================================
  // ERROR CLASSIFICATION
  // ==========================================

  String _errorCode(Object error) {
    if (error is MessageOperationException) {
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

  bool _isDefinitiveWriteFailure(String code) {
    return const {
      'permission-denied',
      'unauthenticated',
      'invalid-argument',
      'failed-precondition',
      'already-exists',
      'not-found',
    }.contains(code);
  }

  // ==========================================
  // AUTHENTICATION SESSION PROTECTION
  // ==========================================

  void _requireCurrent(AuthSessionGuard guard) {
    if (!guard.isCurrent) {
      throw const MessageOperationException('session-changed');
    }
  }

  Future<T> _guarded<T>(
    AuthSessionGuard guard,
    Future<T> Function() operation,
  ) async {
    _requireCurrent(guard);

    final result = await operation();

    _requireCurrent(guard);

    return result;
  }

  // ==========================================
  // PARENT MEMBERSHIP VALIDATION
  // ==========================================

  Future<Conversation> _requireConversation(
    AuthSessionGuard guard,
    String conversationId,
  ) async {
    final conversation = await _guarded(
      guard,
      () => _gateway.readConversation(conversationId: conversationId),
    );

    if (conversation == null) {
      throw const MessageOperationException('not-found');
    }

    if (conversation.id != conversationId) {
      throw const MessageOperationException('invalid-conversation-data');
    }

    if (!conversation.containsParticipant(guard.uid)) {
      throw const MessageOperationException('permission-denied');
    }

    return conversation;
  }

  // ==========================================
  // MESSAGE IDENTITY AND PAYLOAD VALIDATION
  // ==========================================

  Message _requireMatchingMessage({
    required Message message,
    required Conversation conversation,
    required String messageId,
    required String senderUid,
    required String text,
  }) {
    if (message.id != messageId || message.conversationId != conversation.id) {
      throw const MessageOperationException('invalid-message-data');
    }

    if (!conversation.containsParticipant(message.senderUid)) {
      throw const MessageOperationException('invalid-message-data');
    }

    if (message.senderUid != senderUid ||
        message.type != Message.textType ||
        message.text != text) {
      throw const MessageOperationException('message-id-conflict');
    }

    return message;
  }

  Future<Message?> _readExisting(
    AuthSessionGuard guard,
    String conversationId,
    String messageId,
  ) {
    return _guarded(
      guard,
      () => _gateway.readMessage(
        conversationId: conversationId,
        messageId: messageId,
      ),
    );
  }

  // ==========================================
  // FAILED WRITE RECONCILIATION
  // ==========================================

  Future<Message> _reconcileFailedWrite({
    required AuthSessionGuard guard,
    required Conversation conversation,
    required String messageId,
    required String text,
    required Object writeError,
  }) async {
    _requireCurrent(guard);

    final originalCode = _errorCode(writeError);

    Message? existing;

    try {
      existing = await _readExisting(guard, conversation.id, messageId);
    } catch (_) {
      _requireCurrent(guard);

      throw MessageOperationException(
        _isDefinitiveWriteFailure(originalCode)
            ? originalCode
            : 'unknown-commit-outcome',
      );
    }

    if (existing != null) {
      return _requireMatchingMessage(
        message: existing,
        conversation: conversation,
        messageId: messageId,
        senderUid: guard.uid,
        text: text,
      );
    }

    // Do not automatically replay an uncertain write.
    throw MessageOperationException(
      _isDefinitiveWriteFailure(originalCode)
          ? originalCode
          : 'unknown-commit-outcome',
    );
  }

  // ==========================================
  // ACKNOWLEDGED WRITE CONFIRMATION
  // ==========================================

  Future<Message> _confirmCommittedMessage({
    required AuthSessionGuard guard,
    required Conversation conversation,
    required String messageId,
    required String text,
  }) async {
    try {
      return await recoverCommittedRead<Message>(
        read: () async {
          final existing = await _readExisting(
            guard,
            conversation.id,
            messageId,
          );

          if (existing == null) {
            throw const MessageOperationException('unavailable');
          }

          return _requireMatchingMessage(
            message: existing,
            conversation: conversation,
            messageId: messageId,
            senderUid: guard.uid,
            text: text,
          );
        },
        isCurrent: () => guard.isCurrent,
        isTransient: (error) => isTransientReadCode(_errorCode(error)),
      );
    } catch (_) {
      _requireCurrent(guard);

      // The write was acknowledged. Failure to refresh
      // must not trigger another mutation.
      throw const MessageOperationException('committed-refresh-required');
    }
  }

  // ==========================================
  // PUBLIC SEND OPERATION
  // ==========================================

  Future<MessagingResult<Message>> sendTextMessage({
    required String conversationId,
    required String messageId,
    required String text,
  }) async {
    AuthSessionGuard? guard;

    try {
      final uid = _currentUid();

      if (uid == null) {
        throw const MessageOperationException('unauthenticated');
      }

      if (!Conversation.isValidParticipantUid(uid)) {
        throw const MessageOperationException('identity-not-registered');
      }

      if (!Message.isValidConversationId(conversationId)) {
        throw const MessageOperationException('invalid-conversation-id');
      }

      if (!Conversation.isValidMessageId(messageId)) {
        throw const MessageOperationException('invalid-message-id');
      }

      if (!Message.isValidText(text)) {
        throw const MessageOperationException('invalid-message-text');
      }

      final session = AuthSessionGuard(
        uid: uid,
        currentUid: _currentUid,
        changes: _authChanges(),
      );

      guard = session;

      final conversation = await _requireConversation(session, conversationId);

      final existing = await _readExisting(session, conversationId, messageId);

      if (existing != null) {
        final matching = _requireMatchingMessage(
          message: existing,
          conversation: conversation,
          messageId: messageId,
          senderUid: uid,
          text: text,
        );

        _requireCurrent(session);

        return MessagingResult<Message>.success(matching);
      }

      // Submit the atomic write once.
      try {
        await _guarded(
          session,
          () => _gateway.commitMessage(
            conversationId: conversationId,
            messageId: messageId,
            senderUid: uid,
            text: text,
          ),
        );
      } catch (writeError) {
        final reconciled = await _reconcileFailedWrite(
          guard: session,
          conversation: conversation,
          messageId: messageId,
          text: text,
          writeError: writeError,
        );

        _requireCurrent(session);

        return MessagingResult<Message>.success(reconciled);
      }

      final confirmed = await _confirmCommittedMessage(
        guard: session,
        conversation: conversation,
        messageId: messageId,
        text: text,
      );

      _requireCurrent(session);

      return MessagingResult<Message>.success(confirmed);
    } catch (error) {
      if (guard != null && !guard.isCurrent) {
        return MessagingResult<Message>.failure('session-changed');
      }

      return MessagingResult<Message>.failure(_errorCode(error));
    } finally {
      await guard?.close();
    }
  }
}
