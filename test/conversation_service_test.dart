import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/utils/messaging_error_mapper.dart';
import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/services/conversation_service.dart';

final class _TestCursor implements ConversationCursor {
  const _TestCursor();
}

/// Test double for the service contract only.
///
/// Does not simulate Firestore authorization, persistence,
/// concurrency or authentication lifecycle behaviour.
final class _StubConversationService implements ConversationService {
  _StubConversationService({required this.conversation, required this.page});

  final Conversation conversation;

  final ConversationPage page;

  bool shouldFail = false;

  String? lastSentryId;

  String? lastConversationId;

  ConversationCursor? lastCursor;

  @override
  Future<MessagingResult<Conversation>> getOrCreateDirectConversation({
    required String sentryId,
  }) async {
    lastSentryId = sentryId;

    if (shouldFail) {
      return MessagingResult<Conversation>.failure('unavailable');
    }

    return MessagingResult<Conversation>.success(conversation);
  }

  @override
  Future<MessagingResult<Conversation>> getConversation({
    required String conversationId,
  }) async {
    lastConversationId = conversationId;

    if (shouldFail) {
      return MessagingResult<Conversation>.failure('permission-denied');
    }

    return MessagingResult<Conversation>.success(conversation);
  }

  @override
  Future<MessagingResult<ConversationPage>> listConversations({
    ConversationCursor? after,
  }) async {
    lastCursor = after;

    if (shouldFail) {
      return MessagingResult<ConversationPage>.failure('unavailable');
    }

    return MessagingResult<ConversationPage>.success(page);
  }

  @override
  Stream<MessagingResult<ConversationPage>> watchConversations() {
    return Stream.fromFuture(listConversations());
  }
}

void main() {
  const aliceUid = 'test-alice';
  const bobUid = 'test-bob';

  const aliceSentryId = 'SNT-ABCD-EFGH-JKLM';
  const bobSentryId = 'SNT-NPQR-STUV-WXYZ';

  const conversationId = '${aliceSentryId}_$bobSentryId';

  final timestamp = DateTime.utc(2026, 12, 30, 6);

  final conversation = Conversation(
    id: conversationId,
    participantUids: const [aliceUid, bobUid],
    participantSentryIds: const [aliceSentryId, bobSentryId],
    createdBy: aliceUid,
    createdAt: timestamp,
    updatedAt: timestamp,
    lastMessageId: null,
  );

  List<Conversation> generateConversations(int count) {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

    return List.generate(count, (index) {
      final peerUid = 'test-peer-$index';

      final peerSentryId = 'SNT-NPQR-STUV-WXY${alphabet[index]}';

      return Conversation(
        id: Conversation.canonicalId(aliceSentryId, peerSentryId),
        participantUids: [aliceUid, peerUid],
        participantSentryIds: [aliceSentryId, peerSentryId],
        createdBy: aliceUid,
        createdAt: timestamp,
        updatedAt: timestamp,
        lastMessageId: null,
      );
    });
  }

  group('ConversationService - Result contract', () {
    test('CSV-01: Successful result retains its typed payload', () {
      final result = MessagingResult<Conversation>.success(conversation);

      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.hasData, isTrue);
      expect(result.data, same(conversation));
      expect(result.errorCode, isNull);
      expect(result.message, isNull);
    });

    test('CSV-02: Failure contains no data and a controlled message', () {
      final result = MessagingResult<Conversation>.failure('permission-denied');

      expect(result.isSuccess, isFalse);
      expect(result.isFailure, isTrue);
      expect(result.hasData, isFalse);
      expect(result.data, isNull);
      expect(result.errorCode, 'permission-denied');

      expect(
        result.message,
        MessagingErrorMapper.getMessage('permission-denied'),
      );
    });

    test('CSV-03: Unknown errors use a safe fallback description', () {
      const unknownCode = 'synthetic-internal-error';

      final result = MessagingResult<Conversation>.failure(unknownCode);

      expect(result.isFailure, isTrue);
      expect(result.errorCode, unknownCode);

      expect(
        result.message,
        'The messaging operation could not be completed. Please try again.',
      );

      expect(result.message, isNot(contains(unknownCode)));
    });

    test('CSV-04: Distinguishes committed and uncertain outcomes', () {
      final committed = MessagingResult<Conversation>.failure(
        'committed-refresh-required',
      );

      final uncertain = MessagingResult<Conversation>.failure(
        'unknown-commit-outcome',
      );

      expect(committed.isFailure, isTrue);
      expect(uncertain.isFailure, isTrue);

      expect(committed.errorCode, isNot(equals(uncertain.errorCode)));

      expect(committed.message, isNot(equals(uncertain.message)));

      expect(committed.message, contains('Change saved'));
      expect(uncertain.message, contains('could not be confirmed'));
    });
  });

  group('ConversationService - Pagination contract', () {
    test('CSV-05: Empty page represents a valid successful result', () {
      final page = ConversationPage(conversations: []);

      final result = MessagingResult<ConversationPage>.success(page);

      expect(result.isSuccess, isTrue);
      expect(result.hasData, isTrue);
      expect(page.isEmpty, isTrue);
      expect(page.conversations, isEmpty);
      expect(page.mayHaveMore, isFalse);
      expect(page.nextCursor, isNull);
    });

    test('CSV-06: Page defensively copies its conversation collection', () {
      final input = <Conversation>[conversation];

      final page = ConversationPage(conversations: input);

      input.clear();

      expect(page.conversations.length, 1);
      expect(page.conversations.single, conversation);

      expect(
        () => page.conversations.add(conversation),
        throwsUnsupportedError,
      );

      expect(page.mayHaveMore, isFalse);
    });

    test('CSV-07: Full page retains a continuation cursor', () {
      const cursor = _TestCursor();

      final conversations = generateConversations(ConversationService.pageSize);

      final page = ConversationPage(
        conversations: conversations,
        nextCursor: cursor,
      );

      expect(ConversationService.pageSize, 30);
      expect(page.conversations.length, 30);
      expect(page.isEmpty, isFalse);
      expect(page.mayHaveMore, isTrue);
      expect(page.nextCursor, same(cursor));

      expect(
        () => ConversationPage(conversations: conversations),
        throwsArgumentError,
      );
    });

    test('CSV-08: Rejects invalid page sizes and cursor combinations', () {
      const cursor = _TestCursor();

      expect(
        () => ConversationPage(conversations: [], nextCursor: cursor),
        throwsArgumentError,
      );

      expect(
        () =>
            ConversationPage(conversations: [conversation], nextCursor: cursor),
        throwsArgumentError,
      );

      expect(
        () => ConversationPage(
          conversations: generateConversations(31),
          nextCursor: cursor,
        ),
        throwsArgumentError,
      );
    });
  });

  group('ConversationService - Interface contract', () {
    late ConversationPage page;
    late _StubConversationService stub;
    late ConversationService service;

    setUp(() {
      page = ConversationPage(conversations: [conversation]);

      stub = _StubConversationService(conversation: conversation, page: page);

      service = stub;
    });

    test('CSV-09: Supports all four typed service operations', () async {
      final initialized = await service.getOrCreateDirectConversation(
        sentryId: bobSentryId,
      );

      expect(initialized.data, conversation);
      expect(stub.lastSentryId, bobSentryId);

      final retrieved = await service.getConversation(
        conversationId: conversationId,
      );

      expect(retrieved.data, conversation);
      expect(stub.lastConversationId, conversationId);

      const cursor = _TestCursor();

      final listed = await service.listConversations(after: cursor);

      expect(listed.data, same(page));
      expect(stub.lastCursor, same(cursor));

      final observations = await service.watchConversations().toList();

      expect(observations.length, 1);
      expect(observations.single.isSuccess, isTrue);
      expect(observations.single.data, same(page));
    });

    test('CSV-10: Service interface supports typed failures', () async {
      stub.shouldFail = true;

      final initialized = await service.getOrCreateDirectConversation(
        sentryId: bobSentryId,
      );

      final retrieved = await service.getConversation(
        conversationId: conversationId,
      );

      final listed = await service.listConversations();

      final observed = await service.watchConversations().first;

      expect(initialized.isFailure, isTrue);
      expect(initialized.errorCode, 'unavailable');
      expect(initialized.data, isNull);

      expect(retrieved.isFailure, isTrue);
      expect(retrieved.errorCode, 'permission-denied');
      expect(retrieved.data, isNull);

      expect(listed.isFailure, isTrue);
      expect(listed.data, isNull);

      expect(observed.isFailure, isTrue);
      expect(observed.data, isNull);
    });
  });
}
