import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/utils/message_id_generator.dart';
import 'package:project_sentry_mobile_app/core/utils/messaging_error_mapper.dart';
import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_state.dart';
import 'package:project_sentry_mobile_app/models/pending_message.dart';

const _aliceUid = 'test-alice';
const _bobUid = 'test-bob';

const _aliceId = 'SNT-ABCD-EFGH-JKLM';
const _bobId = 'SNT-NPQR-STUV-WXYZ';

const _messageId = 'message-001';
const _text = '  Synthetic message.  ';

final _conversationId = Conversation.canonicalId(_aliceId, _bobId);

final _timestamp = DateTime.utc(2027, 1, 1, 1);

Message _message({
  String id = _messageId,
  String? conversationId,
  String senderUid = _aliceUid,
  String text = _text,
  DateTime? createdAt,
}) {
  return Message(
    id: id,
    conversationId: conversationId ?? _conversationId,
    senderUid: senderUid,
    text: text,
    type: Message.textType,
    createdAt: createdAt ?? _timestamp,
  );
}

PendingMessage _pending({
  String id = _messageId,
  String? conversationId,
  String senderUid = _aliceUid,
  String text = _text,
  DateTime? localCreatedAt,
}) {
  return PendingMessage.sending(
    id: id,
    conversationId: conversationId ?? _conversationId,
    senderUid: senderUid,
    text: text,
    localCreatedAt: localCreatedAt ?? _timestamp,
  );
}

void main() {
  group('MessagingListState', () {
    test('MCT-01: Initial state is idle without data', () {
      final state = MessagingListState<Message>();

      expect(state.isIdle, isTrue);
      expect(state.isLoading, isFalse);
      expect(state.isReady, isFalse);
      expect(state.isEmpty, isFalse);
      expect(state.hasData, isFalse);
      expect(state.hasError, isFalse);
      expect(state.canLoadMore, isFalse);
    });

    test('MCT-02: Initial loading does not represent empty history', () {
      final state = MessagingListState<Message>(
        status: MessagingLoadStatus.loading,
      );

      expect(state.isLoading, isTrue);
      expect(state.isEmpty, isFalse);
      expect(state.items, isEmpty);
      expect(state.canLoadMore, isFalse);
    });

    test('MCT-03: Confirmed empty collection is ready', () {
      final state = MessagingListState<Message>(
        status: MessagingLoadStatus.ready,
      );

      expect(state.isReady, isTrue);
      expect(state.isEmpty, isTrue);
      expect(state.hasData, isFalse);
    });

    test('MCT-04: Records are defensively copied and immutable', () {
      final message = _message();

      final input = <Message>[message];

      final state = MessagingListState<Message>(
        status: MessagingLoadStatus.ready,
        items: input,
      );

      input.clear();

      expect(state.items, [message]);
      expect(state.hasData, isTrue);

      expect(() => state.items.add(message), throwsUnsupportedError);
    });

    test('MCT-05: Controls pagination availability', () {
      final available = MessagingListState<Message>(
        status: MessagingLoadStatus.ready,
        mayHaveMore: true,
      );

      final loading = MessagingListState<Message>(
        status: MessagingLoadStatus.ready,
        mayHaveMore: true,
        isLoadingMore: true,
      );

      expect(available.canLoadMore, isTrue);
      expect(loading.canLoadMore, isFalse);
      expect(loading.isLoadingMore, isTrue);

      expect(
        () => MessagingListState<Message>(
          status: MessagingLoadStatus.ready,
          isLoadingMore: true,
        ),
        throwsArgumentError,
      );
    });

    test('MCT-06: Retains confirmed records after recoverable failure', () {
      final message = _message();

      final state = MessagingListState<Message>(
        status: MessagingLoadStatus.ready,
        items: [message],
        mayHaveMore: true,
        errorCode: 'unavailable',
      );

      expect(state.isReady, isTrue);
      expect(state.hasData, isTrue);
      expect(state.hasError, isTrue);
      expect(state.items, [message]);

      expect(
        state.errorMessage,
        MessagingErrorMapper.getMessage('unavailable'),
      );

      expect(state.canLoadMore, isTrue);
    });

    test('MCT-07: Rejects inconsistent inactive states', () {
      for (final status in [
        MessagingLoadStatus.idle,
        MessagingLoadStatus.loading,
        MessagingLoadStatus.failed,
      ]) {
        expect(
          () => MessagingListState<Message>(
            status: status,
            items: [_message()],
            errorCode: status == MessagingLoadStatus.failed
                ? 'permission-denied'
                : null,
          ),
          throwsArgumentError,
        );
      }

      expect(
        () => MessagingListState<Message>(status: MessagingLoadStatus.failed),
        throwsArgumentError,
      );

      expect(
        () => MessagingListState<Message>(errorCode: 'unknown'),
        throwsArgumentError,
      );

      expect(
        () => MessagingListState<Message>(
          status: MessagingLoadStatus.ready,
          errorCode: '',
        ),
        throwsArgumentError,
      );

      final failure = MessagingListState<Message>(
        status: MessagingLoadStatus.failed,
        errorCode: 'permission-denied',
      );

      expect(failure.isFailed, isTrue);
      expect(failure.items, isEmpty);
      expect(failure.canLoadMore, isFalse);
    });

    test('MCT-08: Represents unresolved history continuity', () {
      final state = MessagingListState<Message>(
        status: MessagingLoadStatus.ready,
        items: [_message()],
        hasHistoryGap: true,
      );

      expect(state.hasHistoryGap, isTrue);
      expect(state.mayHaveMore, isFalse);
      expect(state.canLoadMore, isTrue);

      final resolving = MessagingListState<Message>(
        status: MessagingLoadStatus.ready,
        items: state.items,
        hasHistoryGap: true,
        isLoadingMore: true,
      );

      expect(resolving.canLoadMore, isFalse);

      expect(
        () => MessagingListState<Message>(hasHistoryGap: true),
        throwsArgumentError,
      );
    });
  });

  group('PendingMessage', () {
    test('MCT-09: Preserves original logical send information', () {
      final localTime = DateTime(2027, 1, 1, 9);

      final pending = _pending(localCreatedAt: localTime);

      expect(pending.id, _messageId);
      expect(pending.conversationId, _conversationId);
      expect(pending.senderUid, _aliceUid);
      expect(pending.text, _text);
      expect(pending.localCreatedAt.isUtc, isTrue);
      expect(pending.localCreatedAt, localTime.toUtc());

      expect(pending.isSending, isTrue);
      expect(pending.errorCode, isNull);
      expect(pending.requiresReconciliation, isFalse);
    });

    test('MCT-10: Rejects invalid logical send data', () {
      expect(() => _pending(id: 'invalid/id'), throwsFormatException);

      expect(
        () => _pending(conversationId: 'invalid-conversation'),
        throwsFormatException,
      );

      expect(() => _pending(senderUid: ''), throwsFormatException);

      expect(() => _pending(text: '   '), throwsFormatException);

      expect(
        () => _pending(text: List.filled(2001, 'a').join()),
        throwsFormatException,
      );
    });

    test('MCT-11: Records definitive failures immutably', () {
      final original = _pending();

      final failed = original.withSendFailure('permission-denied');

      expect(original.isSending, isTrue);
      expect(original.errorCode, isNull);

      expect(failed.isFailed, isTrue);
      expect(failed.isSending, isFalse);

      expect(failed.errorCode, 'permission-denied');

      expect(failed.id, original.id);
      expect(failed.text, original.text);
      expect(failed.senderUid, original.senderUid);
      expect(failed.conversationId, original.conversationId);

      expect(failed.localCreatedAt, original.localCreatedAt);

      expect(failed.requiresReconciliation, isFalse);
    });

    test('MCT-12: Classifies ambiguous outcomes conservatively', () {
      for (final code in [
        'unknown-commit-outcome',
        'unavailable',
        'network-request-failed',
        'deadline-exceeded',
        'operation-in-progress',
        'unknown',
        'unrecognized-code',
      ]) {
        final pending = _pending().withSendFailure(code);

        expect(pending.isUncertain, isTrue);
        expect(pending.requiresReconciliation, isTrue);
        expect(pending.errorCode, code);
        expect(pending.id, _messageId);
      }
    });

    test('MCT-13: Acknowledged commits require read-only recovery', () {
      final pending = _pending().withSendFailure('committed-refresh-required');

      expect(pending.isCommittedUnconfirmed, isTrue);
      expect(pending.requiresReconciliation, isTrue);
      expect(pending.isFailed, isFalse);

      expect(
        () => pending.beginRetry(absenceConfirmed: true),
        throwsStateError,
      );
    });

    test('MCT-14: Explicit retry retains the logical identity', () {
      final original = _pending();

      final failed = original.withSendFailure('permission-denied');

      final retried = failed.beginRetry();

      expect(retried.isSending, isTrue);
      expect(retried.errorCode, isNull);
      expect(retried.id, original.id);
      expect(retried.text, original.text);
      expect(retried.senderUid, original.senderUid);

      expect(retried.conversationId, original.conversationId);

      expect(retried.localCreatedAt, original.localCreatedAt);
    });

    test('MCT-15: Guards invalid retries and state transitions', () {
      final sending = _pending();

      expect(sending.beginRetry, throwsStateError);

      expect(() => sending.withSendFailure(''), throwsArgumentError);

      final uncertain = sending.withSendFailure('unknown-commit-outcome');

      expect(uncertain.beginRetry, throwsStateError);

      expect(() => uncertain.withSendFailure('unknown'), throwsStateError);

      final retry = uncertain.beginRetry(absenceConfirmed: true);

      expect(retry.isSending, isTrue);
      expect(retry.id, sending.id);

      final conflict = sending.withSendFailure('message-id-conflict');

      expect(conflict.hasConflict, isTrue);

      expect(
        () => conflict.beginRetry(absenceConfirmed: true),
        throwsStateError,
      );
    });

    test('MCT-16: Reconciles only matching confirmed messages', () {
      final pending = _pending();

      final confirmed = _message(
        createdAt: _timestamp.add(const Duration(seconds: 5)),
      );

      expect(pending.matchesConfirmed(confirmed), isTrue);

      final mismatches = [
        _message(id: 'different-message'),
        _message(senderUid: _bobUid),
        _message(text: 'Different text'),
        _message(
          conversationId: Conversation.canonicalId(
            _aliceId,
            'SNT-2345-6789-ABCD',
          ),
        ),
      ];

      for (final message in mismatches) {
        expect(pending.matchesConfirmed(message), isFalse);
      }
    });
  });

  group('MessageIdGenerator', () {
    test('MCT-17: Generates valid fixed-length message identifiers', () {
      final id = MessageIdGenerator.generate();

      expect(id.length, 32);

      expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));

      expect(Conversation.isValidMessageId(id), isTrue);
    });

    test('MCT-18: Generated identifier sample contains no duplicates', () {
      final identifiers = List.generate(
        1000,
        (_) => MessageIdGenerator.generate(),
      );

      expect(identifiers.toSet().length, 1000);

      expect(identifiers.every(Conversation.isValidMessageId), isTrue);
    });
  });
}
