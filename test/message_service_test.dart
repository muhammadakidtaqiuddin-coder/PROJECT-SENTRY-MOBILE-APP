import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/utils/messaging_error_mapper.dart';
import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/services/message_service.dart';

final class _TestCursor implements MessageCursor {
  const _TestCursor();
}

/// Contract-only service double.
///
/// Does not simulate Firebase persistence, authorization,
/// atomic mutations or authentication lifecycle behaviour.
final class _StubMessageService implements MessageService {
  _StubMessageService({required this.message, required this.page});

  final Message message;

  final MessagePage page;

  bool shouldFail = false;

  String? lastConversationId;

  String? lastMessageId;

  String? lastText;

  MessageCursor? lastCursor;

  @override
  Future<MessagingResult<Message>> sendTextMessage({
    required String conversationId,
    required String messageId,
    required String text,
  }) async {
    lastConversationId = conversationId;
    lastMessageId = messageId;
    lastText = text;

    if (shouldFail) {
      return MessagingResult<Message>.failure('unavailable');
    }

    return MessagingResult<Message>.success(message);
  }

  @override
  Future<MessagingResult<Message>> getMessage({
    required String conversationId,
    required String messageId,
  }) async {
    lastConversationId = conversationId;
    lastMessageId = messageId;

    if (shouldFail) {
      return MessagingResult<Message>.failure('message-not-found');
    }

    return MessagingResult<Message>.success(message);
  }

  @override
  Future<MessagingResult<MessagePage>> listMessages({
    required String conversationId,
    MessageCursor? after,
  }) async {
    lastConversationId = conversationId;
    lastCursor = after;

    if (shouldFail) {
      return MessagingResult<MessagePage>.failure('invalid-message-cursor');
    }

    return MessagingResult<MessagePage>.success(page);
  }

  @override
  Stream<MessagingResult<MessagePage>> watchMessages({
    required String conversationId,
  }) {
    lastConversationId = conversationId;

    if (shouldFail) {
      return Stream.value(
        MessagingResult<MessagePage>.failure('session-changed'),
      );
    }

    return Stream.value(MessagingResult<MessagePage>.success(page));
  }
}

void main() {
  const aliceId = 'SNT-ABCD-EFGH-JKLM';

  const bobId = 'SNT-NPQR-STUV-WXYZ';

  const charlieId = 'SNT-2345-6789-ABCD';

  const aliceUid = 'test-alice';

  final conversationId = Conversation.canonicalId(aliceId, bobId);

  final otherConversationId = Conversation.canonicalId(aliceId, charlieId);

  final timestamp = DateTime.utc(2026, 12, 30, 8);

  Message makeMessage({
    String id = 'message-001',
    String? parent,
    String text = 'Test message',
    DateTime? createdAt,
  }) {
    return Message(
      id: id,
      conversationId: parent ?? conversationId,
      senderUid: aliceUid,
      text: text,
      type: Message.textType,
      createdAt: createdAt ?? timestamp,
    );
  }

  final message = makeMessage();

  List<Message> generateMessages(int count) {
    return List.generate(
      count,
      (index) => makeMessage(
        id: 'message-${index.toString().padLeft(3, '0')}',
        createdAt: timestamp.subtract(Duration(seconds: index)),
      ),
    );
  }

  // ==========================================
  // RESULT CONTRACT
  // ==========================================

  group('MessageService - Result contract', () {
    test('MSV-01: Successful result retains confirmed message', () {
      final result = MessagingResult<Message>.success(message);

      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.hasData, isTrue);
      expect(result.data, same(message));
      expect(result.errorCode, isNull);
      expect(result.message, isNull);
    });

    test('MSV-02: Message failures use controlled descriptions', () {
      const expectedMessages = {
        'message-not-found': 'The requested message could not be found.',
        'message-id-conflict': 'The message identifier is already in use. Refresh before retrying.',
        'invalid-message-cursor':
            'Refresh the message history before loading more.',
      };

      for (final entry in expectedMessages.entries) {
        final result = MessagingResult<Message>.failure(entry.key);

        expect(result.isFailure, isTrue);
        expect(result.hasData, isFalse);
        expect(result.data, isNull);
        expect(result.errorCode, entry.key);
        expect(result.message, entry.value);

        expect(result.message, MessagingErrorMapper.getMessage(entry.key));
      }
    });

    test('MSV-03: Distinguishes committed and uncertain outcomes', () {
      final committed = MessagingResult<Message>.failure(
        'committed-refresh-required',
      );

      final uncertain = MessagingResult<Message>.failure(
        'unknown-commit-outcome',
      );

      expect(committed.isFailure, isTrue);
      expect(uncertain.isFailure, isTrue);
      expect(committed.data, isNull);
      expect(uncertain.data, isNull);

      expect(committed.errorCode, isNot(uncertain.errorCode));

      expect(committed.message, contains('Change saved'));

      expect(uncertain.message, contains('could not be confirmed'));
    });
  });

  // ==========================================
  // PAGINATION CONTRACT
  // ==========================================

  group('MessageService - Pagination contract', () {
    test('MSV-04: Empty history is a valid successful page', () {
      final page = MessagePage(conversationId: conversationId, messages: []);

      final result = MessagingResult<MessagePage>.success(page);

      expect(result.isSuccess, isTrue);
      expect(result.data, same(page));

      expect(page.conversationId, conversationId);
      expect(page.messages, isEmpty);
      expect(page.isEmpty, isTrue);
      expect(page.mayHaveMore, isFalse);
      expect(page.nextCursor, isNull);
    });

    test('MSV-05: Page defensively copies message collection', () {
      final input = <Message>[message];

      final page = MessagePage(conversationId: conversationId, messages: input);

      input.clear();

      expect(page.messages.length, 1);
      expect(page.messages.single, message);

      expect(() => page.messages.add(message), throwsUnsupportedError);

      expect(page.mayHaveMore, isFalse);
    });

    test('MSV-06: Full page retains continuation cursor', () {
      const cursor = _TestCursor();

      final page = MessagePage(
        conversationId: conversationId,
        messages: generateMessages(MessageService.pageSize),
        nextCursor: cursor,
      );

      expect(MessageService.pageSize, 50);
      expect(page.messages.length, 50);
      expect(page.isEmpty, isFalse);
      expect(page.mayHaveMore, isTrue);
      expect(page.nextCursor, same(cursor));
    });

    test('MSV-07: Rejects invalid sizes and cursor combinations', () {
      const cursor = _TestCursor();

      expect(
        () => MessagePage(
          conversationId: conversationId,
          messages: [],
          nextCursor: cursor,
        ),
        throwsArgumentError,
      );

      expect(
        () => MessagePage(
          conversationId: conversationId,
          messages: [message],
          nextCursor: cursor,
        ),
        throwsArgumentError,
      );

      expect(
        () => MessagePage(
          conversationId: conversationId,
          messages: generateMessages(50),
        ),
        throwsArgumentError,
      );

      expect(
        () => MessagePage(
          conversationId: conversationId,
          messages: generateMessages(51),
          nextCursor: cursor,
        ),
        throwsArgumentError,
      );
    });

    test('MSV-08: Rejects invalid parent conversation identity', () {
      expect(
        () => MessagePage(conversationId: 'invalid-conversation', messages: []),
        throwsArgumentError,
      );
    });

    test('MSV-09: Rejects mixed-conversation messages', () {
      final unrelated = makeMessage(
        id: 'message-002',
        parent: otherConversationId,
      );

      expect(
        () => MessagePage(
          conversationId: conversationId,
          messages: [message, unrelated],
        ),
        throwsArgumentError,
      );
    });

    test('MSV-10: Rejects duplicate message identifiers', () {
      expect(
        () => MessagePage(
          conversationId: conversationId,
          messages: [message, message],
        ),
        throwsArgumentError,
      );
    });

    test('MSV-11: Rejects incorrect message ordering', () {
      final older = makeMessage(
        id: 'message-002',
        createdAt: timestamp.subtract(const Duration(seconds: 1)),
      );

      final sameTimeHigherId = makeMessage(id: 'message-003');

      expect(
        () => MessagePage(
          conversationId: conversationId,
          messages: [older, message],
        ),
        throwsArgumentError,
      );

      expect(
        () => MessagePage(
          conversationId: conversationId,
          messages: [message, sameTimeHigherId],
        ),
        throwsArgumentError,
      );
    });

    test('MSV-12: Accepts deterministic timestamp tie-breaking', () {
      final higherId = makeMessage(id: 'message-002');

      final page = MessagePage(
        conversationId: conversationId,
        messages: [higherId, message],
      );

      expect(page.messages.map((item) => item.id).toList(), [
        'message-002',
        'message-001',
      ]);

      expect(page.mayHaveMore, isFalse);
    });
  });

  // ==========================================
  // SERVICE INTERFACE CONTRACT
  // ==========================================

  group('MessageService - Interface contract', () {
    late MessagePage page;

    late _StubMessageService stub;

    late MessageService service;

    setUp(() {
      page = MessagePage(conversationId: conversationId, messages: [message]);

      stub = _StubMessageService(message: message, page: page);

      service = stub;
    });

    test('MSV-13: Supports all four typed service operations', () async {
      final sent = await service.sendTextMessage(
        conversationId: conversationId,
        messageId: message.id,
        text: message.text,
      );

      expect(sent.isSuccess, isTrue);
      expect(sent.data, message);

      expect(stub.lastConversationId, conversationId);

      expect(stub.lastMessageId, message.id);
      expect(stub.lastText, message.text);

      final retrieved = await service.getMessage(
        conversationId: conversationId,
        messageId: message.id,
      );

      expect(retrieved.data, message);
      expect(stub.lastMessageId, message.id);

      const cursor = _TestCursor();

      final listed = await service.listMessages(
        conversationId: conversationId,
        after: cursor,
      );

      expect(listed.data, same(page));
      expect(stub.lastCursor, same(cursor));

      final observed = await service
          .watchMessages(conversationId: conversationId)
          .first;

      expect(observed.isSuccess, isTrue);
      expect(observed.data, same(page));

      expect(stub.lastConversationId, conversationId);
    });

    test('MSV-14: All service operations support typed failures', () async {
      stub.shouldFail = true;

      final sent = await service.sendTextMessage(
        conversationId: conversationId,
        messageId: message.id,
        text: message.text,
      );

      final retrieved = await service.getMessage(
        conversationId: conversationId,
        messageId: message.id,
      );

      final listed = await service.listMessages(conversationId: conversationId);

      final observed = await service
          .watchMessages(conversationId: conversationId)
          .first;

      expect(sent.isFailure, isTrue);
      expect(sent.errorCode, 'unavailable');
      expect(sent.data, isNull);

      expect(retrieved.isFailure, isTrue);
      expect(retrieved.errorCode, 'message-not-found');
      expect(retrieved.data, isNull);

      expect(listed.isFailure, isTrue);
      expect(listed.errorCode, 'invalid-message-cursor');
      expect(listed.data, isNull);

      expect(observed.isFailure, isTrue);
      expect(observed.errorCode, 'session-changed');
      expect(observed.data, isNull);
    });
  });
}
