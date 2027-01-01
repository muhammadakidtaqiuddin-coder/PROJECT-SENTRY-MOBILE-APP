import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/providers/message_controller.dart';
import 'package:project_sentry_mobile_app/services/message_service.dart';

const _aliceUid = 'test-alice';
const _bobUid = 'test-bob';
const _charlieUid = 'test-charlie';

const _aliceId = 'SNT-ABCD-EFGH-JKLM';
const _bobId = 'SNT-NPQR-STUV-WXYZ';
const _charlieId = 'SNT-2345-6789-ABCD';

const _messageId = 'message-001';
const _text = '  Synthetic message.  ';

final _timestamp = DateTime.utc(2027, 1, 1, 1);

Conversation _conversation({
  String ownerUid = _aliceUid,
  String ownerId = _aliceId,
  String peerUid = _bobUid,
  String peerId = _bobId,
}) {
  final ownerFirst = ownerId.compareTo(peerId) < 0;

  return Conversation(
    id: Conversation.canonicalId(ownerId, peerId),
    participantUids: ownerFirst ? [ownerUid, peerUid] : [peerUid, ownerUid],
    participantSentryIds: ownerFirst ? [ownerId, peerId] : [peerId, ownerId],
    createdBy: ownerUid,
    createdAt: _timestamp,
    updatedAt: _timestamp,
    lastMessageId: null,
  );
}

final _primary = _conversation();

final _secondary = _conversation(peerUid: _charlieUid, peerId: _charlieId);

Message _message({
  String id = _messageId,
  String? conversationId,
  String senderUid = _aliceUid,
  String text = _text,
  DateTime? createdAt,
}) {
  return Message(
    id: id,
    conversationId: conversationId ?? _primary.id,
    senderUid: senderUid,
    text: text,
    type: Message.textType,
    createdAt: createdAt ?? _timestamp,
  );
}

List<Message> _generateMessages(int count) {
  return List.generate(
    count,
    (index) => _message(
      id: 'history-${index.toString().padLeft(3, '0')}',
      createdAt: _timestamp.subtract(Duration(seconds: index)),
    ),
  );
}

final class _Cursor implements MessageCursor {
  const _Cursor();
}

typedef _SendRequest = ({String conversationId, String messageId, String text});

/// Service double for controller orchestration tests.
///
/// Does not establish native Firestore persistence,
/// authorization or snapshot metadata behaviour.
final class _FakeMessageService implements MessageService {
  final requests = <_SendRequest>[];

  final readRequests = <({String conversationId, String messageId})>[];

  final observers = <StreamController<MessagingResult<MessagePage>>>[];

  final watchedConversations = <String>[];

  String? sendError;

  MessagingResult<Message> readResult = MessagingResult<Message>.failure(
    'message-not-found',
  );

  MessagingResult<MessagePage>? pageResult;

  Completer<MessagingResult<Message>>? pendingSend;

  Completer<MessagingResult<Message>>? pendingRead;

  Completer<MessagingResult<MessagePage>>? pendingPage;

  int watchCancellations = 0;

  int pageCalls = 0;

  MessageCursor? lastCursor;

  @override
  Future<MessagingResult<Message>> sendTextMessage({
    required String conversationId,
    required String messageId,
    required String text,
  }) async {
    requests.add((
      conversationId: conversationId,
      messageId: messageId,
      text: text,
    ));

    final pending = pendingSend;

    if (pending != null) {
      return pending.future;
    }

    final error = sendError;

    if (error != null) {
      return MessagingResult<Message>.failure(error);
    }

    return MessagingResult<Message>.success(
      _message(id: messageId, conversationId: conversationId, text: text),
    );
  }

  @override
  Future<MessagingResult<Message>> getMessage({
    required String conversationId,
    required String messageId,
  }) async {
    readRequests.add((conversationId: conversationId, messageId: messageId));

    final pending = pendingRead;

    if (pending != null) {
      return pending.future;
    }

    return readResult;
  }

  @override
  Future<MessagingResult<MessagePage>> listMessages({
    required String conversationId,
    MessageCursor? after,
  }) async {
    pageCalls++;

    lastCursor = after;

    final pending = pendingPage;

    if (pending != null) {
      return pending.future;
    }

    return pageResult ??
        MessagingResult<MessagePage>.success(
          MessagePage(conversationId: conversationId, messages: []),
        );
  }

  @override
  Stream<MessagingResult<MessagePage>> watchMessages({
    required String conversationId,
  }) {
    watchedConversations.add(conversationId);

    final observer = StreamController<MessagingResult<MessagePage>>.broadcast(
      sync: true,
      onCancel: () {
        watchCancellations++;
      },
    );

    observers.add(observer);

    return observer.stream;
  }

  void emit(
    List<Message> messages, {
    MessageCursor? cursor,
    String? conversationId,
  }) {
    observers.last.add(
      MessagingResult<MessagePage>.success(
        MessagePage(
          conversationId: conversationId ?? watchedConversations.last,
          messages: messages,
          nextCursor: cursor,
        ),
      ),
    );
  }

  void emitFailure(String code) {
    observers.last.add(MessagingResult<MessagePage>.failure(code));
  }

  Future<void> close() async {
    for (final observer in observers) {
      if (!observer.isClosed) {
        await observer.close();
      }
    }
  }
}

void main() {
  late _FakeMessageService service;

  late MessageController controller;

  int generatedIds = 0;

  Future<void> open([Conversation? conversation]) async {
    controller.activateSession(_aliceUid);

    await controller.openConversation(conversation ?? _primary);

    service.emit([]);
  }

  Future<MessagingResult<Message>> send({String text = _text}) {
    return controller.sendText(text: text);
  }

  Future<MessagingResult<Message>> retry() {
    return controller.retrySend(messageId: _messageId);
  }

  Future<MessagingResult<Message>> reconcile() {
    return controller.reconcileSend(messageId: _messageId);
  }

  Future<void> createFailedSend(String code) async {
    service.sendError = code;

    final result = await send();

    expect(result.errorCode, code);

    expect(controller.pendingMessages.length, 1);

    service.sendError = null;
  }

  setUp(() {
    service = _FakeMessageService();

    generatedIds = 0;

    controller = MessageController(
      service,
      idGenerator: () {
        generatedIds++;

        return 'message-${generatedIds.toString().padLeft(3, '0')}';
      },
      now: () => _timestamp,
    );
  });

  tearDown(() async {
    controller.dispose();

    await service.close();
  });

  // ==========================================
  // CONVERSATION AND OBSERVATION STATE
  // ==========================================

  group('MessageController - Observation', () {
    test(
      'MCT-33: Opens authorized conversation and observes history',
      () async {
        expect(controller.activeUid, isNull);
        expect(controller.state.isIdle, isTrue);

        await controller.openConversation(_primary);

        expect(controller.state.errorCode, 'unauthenticated');

        expect(service.observers, isEmpty);

        controller.activateSession(_aliceUid);

        final opening = controller.openConversation(_primary);

        expect(controller.state.isLoading, isTrue);

        await opening;

        expect(service.watchedConversations, [_primary.id]);

        service.emit([]);

        expect(controller.state.isEmpty, isTrue);

        final unrelated = _conversation(
          ownerUid: _bobUid,
          ownerId: _bobId,
          peerUid: _charlieUid,
          peerId: _charlieId,
        );

        await controller.openConversation(unrelated);

        expect(controller.state.errorCode, 'permission-denied');

        expect(controller.conversationId, isNull);
        expect(controller.state.items, isEmpty);
        expect(service.observers.length, 1);
      },
    );

    test(
      'MCT-34: Isolates conversation switching and obsolete snapshots',
      () async {
        await open();

        service.emit([_message()]);

        expect(controller.state.items.length, 1);

        final previous = service.observers.last;

        await controller.openConversation(_secondary);

        expect(controller.conversationId, _secondary.id);

        expect(controller.state.isLoading, isTrue);
        expect(controller.state.items, isEmpty);

        previous.add(
          MessagingResult<MessagePage>.success(
            MessagePage(conversationId: _primary.id, messages: [_message()]),
          ),
        );

        expect(controller.state.items, isEmpty);

        service.emit([]);

        expect(controller.state.isEmpty, isTrue);
        expect(service.watchCancellations, 1);

        controller.closeConversation();

        expect(controller.conversationId, isNull);
        expect(controller.state.isIdle, isTrue);
      },
    );
  });

  // ==========================================
  // LOGICAL SEND CREATION
  // ==========================================

  group('MessageController - Sending', () {
    test(
      'MCT-35: Tracks pending send and replaces it with confirmed data',
      () async {
        await open();

        final gate = Completer<MessagingResult<Message>>();

        service.pendingSend = gate;

        final operation = send();

        expect(controller.pendingMessages.length, 1);

        final pending = controller.pendingMessages.single;

        expect(pending.isSending, isTrue);
        expect(pending.id, _messageId);
        expect(pending.senderUid, _aliceUid);
        expect(pending.text, _text);

        expect(controller.state.items, isEmpty);

        expect(
          () => controller.pendingMessages.clear(),
          throwsUnsupportedError,
        );

        final confirmed = _message(
          createdAt: _timestamp.add(const Duration(seconds: 1)),
        );

        gate.complete(MessagingResult<Message>.success(confirmed));

        final result = await operation;

        expect(result.isSuccess, isTrue);
        expect(result.data, confirmed);

        expect(controller.pendingMessages, isEmpty);

        expect(controller.state.items, [confirmed]);

        expect(service.requests.single.text, _text);
        expect(generatedIds, 1);

        service.emit([confirmed]);

        expect(controller.state.items, [confirmed]);
      },
    );

    test(
      'MCT-36: Rejects invalid send preconditions without mutation',
      () async {
        expect((await send()).errorCode, 'unauthenticated');

        controller.activateSession(_aliceUid);

        expect((await send()).errorCode, 'not-found');

        await controller.openConversation(_primary);

        expect((await send()).errorCode, 'failed-precondition');

        service.emit([]);

        for (final text in ['', '   ', List.filled(2001, 'a').join()]) {
          expect((await send(text: text)).errorCode, 'invalid-message-text');
        }

        expect(service.requests, isEmpty);
        expect(controller.pendingMessages, isEmpty);
        expect(generatedIds, 0);
      },
    );

    test(
      'MCT-37: Retries definitive rejection with original identifier',
      () async {
        await open();

        await createFailedSend('permission-denied');

        final failed = controller.pendingMessages.single;

        expect(failed.isFailed, isTrue);

        final result = await retry();

        expect(result.isSuccess, isTrue);

        expect(service.requests.length, 2);

        expect(service.requests[0], service.requests[1]);

        expect(generatedIds, 1);
        expect(controller.pendingMessages, isEmpty);

        expect(controller.state.items.single.id, failed.id);
      },
    );
  });

  // ==========================================
  // RETRY AND RECONCILIATION
  // ==========================================

  group('MessageController - Reconciliation', () {
    test(
      'MCT-38: Checks confirmed absence before retrying uncertain send',
      () async {
        await open();

        await createFailedSend('unknown-commit-outcome');

        expect(controller.pendingMessages.single.isUncertain, isTrue);

        final gate = Completer<MessagingResult<Message>>();

        service.pendingRead = gate;

        final operation = retry();

        expect(service.readRequests.length, 1);
        expect(service.requests.length, 1);

        gate.complete(MessagingResult<Message>.failure('message-not-found'));

        final result = await operation;

        expect(result.isSuccess, isTrue);
        expect(service.requests.length, 2);

        expect(service.requests[0], service.requests[1]);

        expect(generatedIds, 1);
        expect(controller.pendingMessages, isEmpty);
      },
    );

    test(
      'MCT-39: Reconciles uncertain send without repeating mutation',
      () async {
        await open();

        await createFailedSend('unknown-commit-outcome');

        final confirmed = _message();

        service.readResult = MessagingResult<Message>.success(confirmed);

        final result = await retry();

        expect(result.isSuccess, isTrue);
        expect(result.data, confirmed);

        expect(service.readRequests.length, 1);
        expect(service.requests.length, 1);

        expect(controller.pendingMessages, isEmpty);
        expect(controller.state.items, [confirmed]);
      },
    );

    test(
      'MCT-40: Acknowledged commit permits only read reconciliation',
      () async {
        await open();

        await createFailedSend('committed-refresh-required');

        expect(
          controller.pendingMessages.single.isCommittedUnconfirmed,
          isTrue,
        );

        final rejected = await retry();

        expect(rejected.errorCode, 'committed-refresh-required');

        expect(service.requests.length, 1);
        expect(service.readRequests, isEmpty);

        final missing = await reconcile();

        expect(missing.errorCode, 'message-not-found');

        expect(
          controller.pendingMessages.single.isCommittedUnconfirmed,
          isTrue,
        );

        service.readResult = MessagingResult<Message>.success(_message());

        final confirmed = await reconcile();

        expect(confirmed.isSuccess, isTrue);

        expect(controller.pendingMessages, isEmpty);
        expect(service.requests.length, 1);
        expect(service.readRequests.length, 2);
      },
    );

    test(
      'MCT-41: Rejects conflicting persisted message without overwrite',
      () async {
        await open();

        await createFailedSend('unknown-commit-outcome');

        service.readResult = MessagingResult<Message>.success(
          _message(text: 'Conflicting text'),
        );

        final result = await reconcile();

        expect(result.errorCode, 'message-id-conflict');

        expect(controller.pendingMessages.single.hasConflict, isTrue);

        expect((await retry()).errorCode, 'message-id-conflict');

        expect(service.requests.length, 1);
      },
    );

    test(
      'MCT-42: Does not replay mutation following failed reconciliation',
      () async {
        await open();

        await createFailedSend('unknown-commit-outcome');

        for (final code in [
          'permission-denied',
          'unavailable',
          'deadline-exceeded',
        ]) {
          service.readResult = MessagingResult<Message>.failure(code);

          final result = await retry();

          expect(result.errorCode, code);

          expect(controller.pendingMessages.single.isUncertain, isTrue);

          expect(service.requests.length, 1);
        }

        expect(service.readRequests.length, 3);
      },
    );
  });

  // ==========================================
  // OBSERVATION AND SEND RACES
  // ==========================================

  group('MessageController - Concurrent outcomes', () {
    test(
      'MCT-43: Confirmed observation supersedes delayed send failure',
      () async {
        await open();

        final gate = Completer<MessagingResult<Message>>();

        service.pendingSend = gate;

        final operation = send();

        final confirmed = _message();

        service.emit([confirmed]);

        expect(controller.pendingMessages, isEmpty);
        expect(controller.state.items, [confirmed]);

        gate.complete(
          MessagingResult<Message>.failure('unknown-commit-outcome'),
        );

        final result = await operation;

        expect(result.isSuccess, isTrue);
        expect(result.data, confirmed);

        expect(controller.pendingMessages, isEmpty);
        expect(service.requests.length, 1);
      },
    );

    test(
      'MCT-44: Conflicting live record blocks pending mutation retry',
      () async {
        await open();

        final gate = Completer<MessagingResult<Message>>();

        service.pendingSend = gate;

        final operation = send();

        service.emit([
          _message(senderUid: _bobUid, text: 'Different logical message'),
        ]);

        expect(controller.pendingMessages.single.hasConflict, isTrue);

        gate.complete(MessagingResult<Message>.failure('permission-denied'));

        final result = await operation;

        expect(result.errorCode, 'message-id-conflict');

        expect((await retry()).errorCode, 'message-id-conflict');

        expect(service.requests.length, 1);
      },
    );

    test(
      'MCT-45: Retains pending sends only in originating conversation',
      () async {
        await open();

        await createFailedSend('permission-denied');

        await controller.openConversation(_secondary);

        service.emit([]);

        expect(controller.pendingMessages, isEmpty);

        expect((await retry()).errorCode, 'message-not-found');

        await controller.openConversation(_primary);

        service.emit([]);

        expect(controller.pendingMessages.single.id, _messageId);

        expect(controller.pendingMessages.single.isFailed, isTrue);

        final gate = Completer<MessagingResult<Message>>();

        service.pendingSend = gate;

        final operation = retry();

        await controller.openConversation(_secondary);

        service.emit([]);

        gate.complete(MessagingResult<Message>.success(_message()));

        final result = await operation;

        expect(result.errorCode, 'session-changed');

        expect(controller.state.items, isEmpty);
        expect(controller.pendingMessages, isEmpty);

        await controller.openConversation(_primary);

        service.emit([_message()]);

        expect(controller.pendingMessages, isEmpty);
        expect(controller.state.items.length, 1);
      },
    );

    test(
      'MCT-46: Clears pending sends after authentication transition',
      () async {
        await open();

        final gate = Completer<MessagingResult<Message>>();

        service.pendingSend = gate;

        final operation = send();

        expect(controller.pendingMessages.length, 1);

        controller.activateSession(null);

        expect(controller.activeUid, isNull);
        expect(controller.conversationId, isNull);
        expect(controller.pendingMessages, isEmpty);
        expect(controller.state.isIdle, isTrue);

        controller.activateSession(_bobUid);

        await controller.openConversation(_primary);

        service.emit([]);

        gate.complete(MessagingResult<Message>.success(_message()));

        final result = await operation;

        expect(result.errorCode, 'session-changed');
        expect(result.data, isNull);

        expect(controller.activeUid, _bobUid);
        expect(controller.pendingMessages, isEmpty);
        expect(controller.state.items, isEmpty);
      },
    );

    test(
      'MCT-47: Rejects duplicate retry and reconciliation requests',
      () async {
        await open();

        await createFailedSend('unknown-commit-outcome');

        final gate = Completer<MessagingResult<Message>>();

        service.pendingRead = gate;

        final operation = retry();

        expect((await retry()).errorCode, 'operation-in-progress');

        expect((await reconcile()).errorCode, 'operation-in-progress');

        expect(service.readRequests.length, 1);

        gate.complete(MessagingResult<Message>.failure('unavailable'));

        expect((await operation).errorCode, 'unavailable');

        expect(service.requests.length, 1);
      },
    );
  });

  // ==========================================
  // BASIC HISTORY PAGINATION
  // ==========================================

  group('MessageController - Pagination', () {
    test(
      'MCT-48: Loads older history and rejects obsolete page results',
      () async {
        await open();

        final records = _generateMessages(51);

        const cursor = _Cursor();

        service.emit(records.take(50).toList(), cursor: cursor);

        service.pageResult = MessagingResult<MessagePage>.success(
          MessagePage(conversationId: _primary.id, messages: [records.last]),
        );

        await controller.loadMore();

        expect(controller.state.items, records);
        expect(service.lastCursor, same(cursor));

        expect(controller.state.canLoadMore, isFalse);

        // Identical live snapshots preserve loaded history.
        service.emit(records.take(50).toList(), cursor: cursor);

        expect(controller.state.items.length, 51);

        await controller.refresh();

        service.emit(records.take(50).toList(), cursor: cursor);

        final gate = Completer<MessagingResult<MessagePage>>();

        service.pendingPage = gate;

        final operation = controller.loadMore();

        expect(controller.state.isLoadingMore, isTrue);

        final updated = records.skip(1).toList();

        service.emit(updated, cursor: cursor);

        gate.complete(
          MessagingResult<MessagePage>.success(
            MessagePage(conversationId: _primary.id, messages: [records.last]),
          ),
        );

        await operation;

        expect(controller.state.items, updated);
        expect(controller.state.isLoadingMore, isFalse);
        expect(controller.state.hasError, isFalse);
      },
    );

    test(
      'MCT-49: Preserves recoverable history and clears denied state',
      () async {
        await open();

        final records = _generateMessages(50);

        service.emit(records, cursor: const _Cursor());

        service.pageResult = MessagingResult<MessagePage>.failure(
          'unavailable',
        );

        await controller.loadMore();

        expect(controller.state.items, records);
        expect(controller.state.isReady, isTrue);

        expect(controller.state.errorCode, 'unavailable');
        expect(controller.state.canLoadMore, isTrue);

        service.pageResult = MessagingResult<MessagePage>.failure(
          'permission-denied',
        );

        await controller.loadMore();

        expect(controller.state.isFailed, isTrue);
        expect(controller.state.items, isEmpty);
        expect(controller.conversationId, isNull);
      },
    );
  });

  // ==========================================
  // CONTROLLER LIFECYCLE AND IDENTITY
  // ==========================================

  group('MessageController - Lifecycle', () {
    test('MCT-50: Disposal suppresses outstanding send results', () async {
      await open();

      final gate = Completer<MessagingResult<Message>>();

      service.pendingSend = gate;

      var notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      final operation = send();

      controller.dispose();

      final before = notifications;

      gate.complete(MessagingResult<Message>.success(_message()));

      final result = await operation;

      expect(result.errorCode, 'session-changed');
      expect(result.data, isNull);

      expect(controller.pendingMessages, isEmpty);
      expect(controller.state.items, isEmpty);
      expect(controller.activeUid, isNull);

      expect(notifications, before);

      controller.dispose();
    });

    test(
      'MCT-51: Avoids allocating a known existing message identifier',
      () async {
        await open();

        service.emit([_message(id: 'message-001')]);

        final result = await send();

        expect(result.isSuccess, isTrue);

        expect(generatedIds, 2);

        expect(service.requests.single.messageId, 'message-002');

        expect(controller.state.items.length, 2);
      },
    );

    test(
      'MCT-52: Rejects invalid observed records and invalidates session',
      () async {
        await open();

        service.emit([_message(senderUid: 'test-outsider')]);

        expect(controller.state.errorCode, 'invalid-message-data');

        expect(controller.state.items, isEmpty);

        await controller.refresh();

        service.emit([]);

        await createFailedSend('unknown-commit-outcome');

        service.emitFailure('session-changed');

        expect(controller.activeUid, isNull);
        expect(controller.conversationId, isNull);
        expect(controller.pendingMessages, isEmpty);
        expect(controller.state.items, isEmpty);

        expect(controller.state.errorCode, 'session-changed');
      },
    );
  });
}
