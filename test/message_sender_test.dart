import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/services/message_sender.dart';

const _aliceUid = 'test-alice';

const _bobUid = 'test-bob';

const _aliceId = 'SNT-ABCD-EFGH-JKLM';

const _bobId = 'SNT-NPQR-STUV-WXYZ';

const _charlieId = 'SNT-2345-6789-ABCD';

const _messageId = 'message-001';

const _messageText = 'Test message';

final _conversationId = Conversation.canonicalId(_aliceId, _bobId);

final _timestamp = DateTime.utc(2026, 12, 30, 8);

Conversation _makeConversation({
  String peerId = _bobId,
  String peerUid = _bobUid,
}) {
  final pair = Conversation.canonicalId(_aliceId, peerId);

  final aliceFirst = _aliceId.compareTo(peerId) < 0;

  return Conversation(
    id: pair,
    participantUids: aliceFirst ? [_aliceUid, peerUid] : [peerUid, _aliceUid],
    participantSentryIds: aliceFirst ? [_aliceId, peerId] : [peerId, _aliceId],
    createdBy: _aliceUid,
    createdAt: _timestamp,
    updatedAt: _timestamp,
    lastMessageId: null,
  );
}

Message _makeMessage({
  String id = _messageId,
  String? conversationId,
  String senderUid = _aliceUid,
  String text = _messageText,
}) {
  return Message(
    id: id,
    conversationId: conversationId ?? _conversationId,
    senderUid: senderUid,
    text: text,
    type: Message.textType,
    createdAt: _timestamp,
  );
}

/// In-memory sender gateway.
///
/// Simulates persistence outcomes for orchestration tests.
/// Does not establish actual Firestore atomicity or rules.
final class _FakeMessageSendGateway implements MessageSendGateway {
  Conversation? parent = _makeConversation();

  Message? persisted;

  Object? writeError;

  bool persistOnWriteError = false;

  bool skipPersistence = false;

  int postWriteFailuresRemaining = 0;

  int parentReads = 0;

  int messageReads = 0;

  int writeAttempts = 0;

  String? writtenConversationId;

  String? writtenMessageId;

  String? writtenSenderUid;

  String? writtenText;

  void Function()? onParentRead;

  void Function()? onCommit;

  @override
  Future<Conversation?> readConversation({
    required String conversationId,
  }) async {
    parentReads++;

    onParentRead?.call();

    return parent;
  }

  @override
  Future<Message?> readMessage({
    required String conversationId,
    required String messageId,
  }) async {
    messageReads++;

    if (writeAttempts > 0 && postWriteFailuresRemaining > 0) {
      postWriteFailuresRemaining--;

      throw const MessageOperationException('unavailable');
    }

    return persisted;
  }

  @override
  Future<void> commitMessage({
    required String conversationId,
    required String messageId,
    required String senderUid,
    required String text,
  }) async {
    writeAttempts++;

    writtenConversationId = conversationId;

    writtenMessageId = messageId;

    writtenSenderUid = senderUid;

    writtenText = text;

    if (!skipPersistence && (writeError == null || persistOnWriteError)) {
      persisted = _makeMessage(
        id: messageId,
        conversationId: conversationId,
        senderUid: senderUid,
        text: text,
      );
    }

    onCommit?.call();

    final error = writeError;

    if (error != null) {
      throw error;
    }
  }
}

void main() {
  late _FakeMessageSendGateway gateway;

  late StreamController<String?> authChanges;

  late MessageSender sender;

  String? currentUid;

  void changeSession(String? uid) {
    currentUid = uid;

    authChanges.add(uid);
  }

  Future<MessagingResult<Message>> send({
    String? conversationId,
    String messageId = _messageId,
    String text = _messageText,
  }) {
    return sender.sendTextMessage(
      conversationId: conversationId ?? _conversationId,
      messageId: messageId,
      text: text,
    );
  }

  setUp(() {
    gateway = _FakeMessageSendGateway();

    currentUid = _aliceUid;

    authChanges = StreamController<String?>.broadcast(sync: true);

    sender = MessageSender(
      gateway: gateway,
      currentUid: () => currentUid,
      authChanges: () => authChanges.stream,
    );
  });

  tearDown(() async {
    await authChanges.close();
  });

  // ==========================================
  // AUTHENTICATION AND INPUT VALIDATION
  // ==========================================

  group('MessageSender - Input validation', () {
    test('MSV-15: Rejects unauthenticated sending', () async {
      currentUid = null;

      final result = await send();

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'unauthenticated');
      expect(result.data, isNull);

      expect(gateway.parentReads, 0);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-16: Rejects invalid conversation identity', () async {
      final result = await send(conversationId: 'invalid-conversation');

      expect(result.errorCode, 'invalid-conversation-id');

      expect(gateway.parentReads, 0);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-17: Rejects invalid message identifier', () async {
      for (final id in ['', 'invalid/id', '__reserved__']) {
        final result = await send(messageId: id);

        expect(result.errorCode, 'invalid-message-id');
      }

      expect(gateway.parentReads, 0);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-18: Rejects blank and oversized text', () async {
      final oversized = List.filled(2001, 'a').join();

      for (final text in ['', '   ', oversized]) {
        final result = await send(text: text);

        expect(result.errorCode, 'invalid-message-text');
      }

      expect(gateway.parentReads, 0);
      expect(gateway.writeAttempts, 0);
    });
  });

  // ==========================================
  // CONVERSATION MEMBERSHIP
  // ==========================================

  group('MessageSender - Conversation membership', () {
    test('MSV-19: Rejects an absent parent conversation', () async {
      gateway.parent = null;

      final result = await send();

      expect(result.errorCode, 'not-found');
      expect(result.data, isNull);

      expect(gateway.messageReads, 0);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-20: Rejects unrelated account membership', () async {
      currentUid = 'test-outsider';

      final result = await send();

      expect(result.errorCode, 'permission-denied');

      expect(gateway.messageReads, 0);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-21: Rejects an unexpected parent identity', () async {
      gateway.parent = _makeConversation(
        peerId: _charlieId,
        peerUid: 'test-charlie',
      );

      final result = await send();

      expect(result.errorCode, 'invalid-conversation-data');

      expect(gateway.messageReads, 0);
      expect(gateway.writeAttempts, 0);
    });
  });

  // ==========================================
  // PERSISTENCE AND STABLE IDENTITY
  // ==========================================

  group('MessageSender - Persistence and identity', () {
    test('MSV-22: Sends exact text with authenticated sender', () async {
      const text = '  Preserve this text.  ';

      final result = await send(text: text);

      expect(result.isSuccess, isTrue, reason: result.message);

      expect(gateway.writeAttempts, 1);
      expect(gateway.messageReads, 2);

      expect(gateway.writtenConversationId, _conversationId);

      expect(gateway.writtenMessageId, _messageId);

      expect(gateway.writtenSenderUid, _aliceUid);

      expect(gateway.writtenText, text);

      expect(result.data, gateway.persisted);
      expect(result.data!.text, text);
      expect(result.data!.senderUid, _aliceUid);
      expect(result.data!.type, Message.textType);
    });

    test('MSV-23: Reuses matching existing message', () async {
      gateway.persisted = _makeMessage();

      final result = await send();

      expect(result.isSuccess, isTrue);
      expect(result.data, gateway.persisted);

      expect(gateway.messageReads, 1);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-24: Rejects conflicting message text', () async {
      final existing = _makeMessage(text: 'Original text');

      gateway.persisted = existing;

      final result = await send();

      expect(result.errorCode, 'message-id-conflict');

      expect(result.data, isNull);
      expect(gateway.persisted, existing);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-25: Rejects message owned by another sender', () async {
      gateway.persisted = _makeMessage(senderUid: _bobUid);

      final result = await send();

      expect(result.errorCode, 'message-id-conflict');

      expect(result.data, isNull);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-26: Rejects unexpected persisted identity', () async {
      gateway.persisted = _makeMessage(id: 'different-message');

      final result = await send();

      expect(result.errorCode, 'invalid-message-data');

      expect(result.data, isNull);
      expect(gateway.writeAttempts, 0);
    });
  });

  // ==========================================
  // WRITE OUTCOME RECONCILIATION
  // ==========================================

  group('MessageSender - Reconciliation', () {
    test('MSV-27: Preserves definitive write rejection', () async {
      gateway.writeError = const MessageOperationException('permission-denied');

      final result = await send();

      expect(result.errorCode, 'permission-denied');

      expect(result.data, isNull);
      expect(gateway.persisted, isNull);
      expect(gateway.writeAttempts, 1);
      expect(gateway.messageReads, 2);
    });

    test('MSV-28: Reconciles matching concurrent creation', () async {
      gateway.writeError = const MessageOperationException('permission-denied');

      // Simulate another request committing the same
      // logical message before this request is rejected.
      gateway.persistOnWriteError = true;

      final result = await send();

      expect(result.isSuccess, isTrue);
      expect(result.data, gateway.persisted);
      expect(gateway.writeAttempts, 1);
      expect(gateway.messageReads, 2);
    });

    test('MSV-29: Rejects conflicting concurrent creation', () async {
      gateway.writeError = const MessageOperationException('permission-denied');

      gateway.onCommit = () {
        gateway.persisted = _makeMessage(
          text: 'Conflicting concurrent message',
        );
      };

      final result = await send();

      expect(result.errorCode, 'message-id-conflict');

      expect(result.data, isNull);
      expect(gateway.writeAttempts, 1);
    });

    test('MSV-30: Does not replay an uncertain write', () async {
      gateway.writeError = const MessageOperationException('unavailable');

      final result = await send();

      expect(result.errorCode, 'unknown-commit-outcome');

      expect(result.data, isNull);
      expect(gateway.writeAttempts, 1);
      expect(gateway.messageReads, 2);
    });

    test('MSV-31: Recovers transient post-commit reads', () async {
      gateway.postWriteFailuresRemaining = 2;

      final result = await send();

      expect(result.isSuccess, isTrue);
      expect(result.data, gateway.persisted);

      expect(gateway.writeAttempts, 1);

      // Initial absence check plus three confirmation reads.
      expect(gateway.messageReads, 4);
    });

    test('MSV-32: Reports acknowledged but unconfirmed write', () async {
      gateway.postWriteFailuresRemaining = 3;

      final result = await send();

      expect(result.errorCode, 'committed-refresh-required');

      expect(result.data, isNull);

      expect(gateway.persisted, isNotNull);
      expect(gateway.writeAttempts, 1);
      expect(gateway.messageReads, 4);
    });
  });

  // ==========================================
  // AUTHENTICATION SESSION ISOLATION
  // ==========================================

  group('MessageSender - Session isolation', () {
    test('MSV-33: Prevents mutation after session transition', () async {
      gateway.onParentRead = () {
        changeSession(null);
        changeSession(_aliceUid);
      };

      final result = await send();

      expect(result.errorCode, 'session-changed');

      expect(result.data, isNull);
      expect(gateway.writeAttempts, 0);
    });

    test('MSV-34: Suppresses result after committed session change', () async {
      gateway.onCommit = () {
        changeSession(_bobUid);
      };

      final result = await send();

      expect(result.errorCode, 'session-changed');

      expect(result.data, isNull);

      // Session invalidation cannot undo a committed write.
      expect(gateway.persisted, isNotNull);
      expect(gateway.writeAttempts, 1);
    });
  });
}
