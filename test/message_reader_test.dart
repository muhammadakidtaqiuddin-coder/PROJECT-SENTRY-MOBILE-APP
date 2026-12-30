import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/services/message_reader.dart';
import 'package:project_sentry_mobile_app/services/message_sender.dart';
import 'package:project_sentry_mobile_app/services/message_service.dart';

const _aliceUid = 'test-alice';
const _bobUid = 'test-bob';

const _aliceId = 'SNT-ABCD-EFGH-JKLM';
const _bobId = 'SNT-NPQR-STUV-WXYZ';
const _charlieId = 'SNT-2345-6789-ABCD';

const _messageId = 'message-001';

final _conversationId = Conversation.canonicalId(_aliceId, _bobId);

final _otherConversationId = Conversation.canonicalId(_aliceId, _charlieId);

final _timestamp = DateTime.utc(2026, 12, 30, 8);

Conversation _makeConversation({
  String peerId = _bobId,
  String peerUid = _bobUid,
}) {
  final aliceFirst = _aliceId.compareTo(peerId) < 0;

  return Conversation(
    id: Conversation.canonicalId(_aliceId, peerId),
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
  DateTime? createdAt,
}) {
  return Message(
    id: id,
    conversationId: conversationId ?? _conversationId,
    senderUid: senderUid,
    text: 'Test message',
    type: Message.textType,
    createdAt: createdAt ?? _timestamp,
  );
}

List<Message> _generateMessages(int count) {
  return List.generate(
    count,
    (index) => _makeMessage(
      id: 'message-${index.toString().padLeft(3, '0')}',
      createdAt: _timestamp.subtract(Duration(seconds: index)),
    ),
  );
}

final class _FakeCursor implements MessageCursor {
  const _FakeCursor();
}

/// Simulates confirmed gateway responses.
///
/// Native Firestore behaviour remains subject
/// to Android integration validation.
final class _FakeMessageReadGateway implements MessageReadGateway {
  Conversation? parent = _makeConversation();

  Message? message = _makeMessage();

  MessageReadBatch page = (messages: <Message>[], nextAnchor: null);

  Object? parentError;
  Object? messageError;
  Object? pageError;

  Completer<Conversation?>? pendingParent;

  Completer<Message?>? pendingMessage;

  int parentReads = 0;
  int messageReads = 0;
  int pageReads = 0;

  int watchCalls = 0;
  int watchCancellations = 0;

  String? lastConversationId;
  String? lastMessageId;

  Object? lastAnchor;

  late final live = StreamController<MessageReadBatch>.broadcast(
    sync: true,
    onCancel: () {
      watchCancellations++;
    },
  );

  @override
  Future<Conversation?> readConversation({
    required String conversationId,
  }) async {
    parentReads++;

    lastConversationId = conversationId;

    final error = parentError;

    if (error != null) {
      throw error;
    }

    final pending = pendingParent;

    if (pending != null) {
      return pending.future;
    }

    return parent;
  }

  @override
  Future<Message?> readMessage({
    required String conversationId,
    required String messageId,
  }) async {
    messageReads++;

    lastConversationId = conversationId;
    lastMessageId = messageId;

    final error = messageError;

    if (error != null) {
      throw error;
    }

    final pending = pendingMessage;

    if (pending != null) {
      return pending.future;
    }

    return message;
  }

  @override
  Future<MessageReadBatch> readPage({
    required String conversationId,
    Object? after,
  }) async {
    pageReads++;

    lastConversationId = conversationId;
    lastAnchor = after;

    final error = pageError;

    if (error != null) {
      throw error;
    }

    return page;
  }

  @override
  Stream<MessageReadBatch> watchPages({required String conversationId}) {
    watchCalls++;

    lastConversationId = conversationId;

    return live.stream;
  }

  void emit(List<Message> messages, {Object? anchor}) {
    live.add((messages: messages, nextAnchor: anchor));
  }

  Future<void> close() async {
    if (!live.isClosed) {
      await live.close();
    }
  }
}

void main() {
  late _FakeMessageReadGateway gateway;

  late StreamController<String?> authChanges;

  late MessageReader reader;

  String? currentUid;

  const observationTimeout = Duration(seconds: 5);

  void changeSession(String? uid) {
    currentUid = uid;

    authChanges.add(uid);
  }

  Future<void> flushEvents() {
    return Future<void>.delayed(Duration.zero);
  }

  Future<MessagingResult<Message>> get({
    String? conversationId,
    String messageId = _messageId,
  }) {
    return reader.getMessage(
      conversationId: conversationId ?? _conversationId,
      messageId: messageId,
    );
  }

  Future<MessagingResult<MessagePage>> list({
    String? conversationId,
    MessageCursor? after,
  }) {
    return reader.listMessages(
      conversationId: conversationId ?? _conversationId,
      after: after,
    );
  }

  Stream<MessagingResult<MessagePage>> watch({String? conversationId}) {
    return reader.watchMessages(
      conversationId: conversationId ?? _conversationId,
    );
  }

  Future<MessageCursor> issueCursor() async {
    gateway.page = (messages: _generateMessages(50), nextAnchor: Object());

    final result = await list();

    expect(result.isSuccess, isTrue, reason: result.message);

    return result.data!.nextCursor!;
  }

  Future<MessagingResult<MessagePage>> nextResult(
    StreamIterator<MessagingResult<MessagePage>> iterator,
  ) async {
    expect(await iterator.moveNext().timeout(observationTimeout), isTrue);

    return iterator.current;
  }

  Future<void> expectEnded(
    StreamIterator<MessagingResult<MessagePage>> iterator,
  ) async {
    expect(await iterator.moveNext().timeout(observationTimeout), isFalse);
  }

  setUp(() {
    gateway = _FakeMessageReadGateway();

    currentUid = _aliceUid;

    authChanges = StreamController<String?>.broadcast(sync: true);

    reader = MessageReader(
      gateway: gateway,
      currentUid: () => currentUid,
      authChanges: authChanges.stream,
    );
  });

  tearDown(() async {
    await reader.close();

    await gateway.close();

    if (!authChanges.isClosed) {
      await authChanges.close();
    }
  });

  // ==========================================
  // AUTHENTICATION AND AUTHORIZATION
  // ==========================================

  group('MessageReader - Authorization', () {
    test('MSV-35: Rejects unauthenticated retrieval', () async {
      changeSession(null);

      final direct = await get();
      final history = await list();

      expect(direct.errorCode, 'unauthenticated');
      expect(history.errorCode, 'unauthenticated');
      expect(direct.data, isNull);
      expect(history.data, isNull);

      expect(gateway.parentReads, 0);
      expect(gateway.messageReads, 0);
      expect(gateway.pageReads, 0);
    });

    test('MSV-36: Rejects invalid document identifiers', () async {
      final invalidParent = await get(conversationId: 'invalid-conversation');

      final invalidChild = await get(messageId: 'invalid/id');

      final invalidHistory = await list(conversationId: 'invalid-conversation');

      expect(invalidParent.errorCode, 'invalid-conversation-id');

      expect(invalidChild.errorCode, 'invalid-message-id');

      expect(invalidHistory.errorCode, 'invalid-conversation-id');

      expect(gateway.parentReads, 0);
    });

    test('MSV-37: Distinguishes missing and denied parent', () async {
      gateway.parent = null;

      final absent = await get();

      expect(absent.errorCode, 'not-found');

      gateway.parentError = const MessageOperationException(
        'permission-denied',
      );

      final denied = await list();

      expect(denied.errorCode, 'permission-denied');

      expect(gateway.messageReads, 0);
      expect(gateway.pageReads, 0);
    });

    test('MSV-38: Rejects wrong parent and unrelated member', () async {
      gateway.parent = _makeConversation(
        peerId: _charlieId,
        peerUid: 'test-charlie',
      );

      final wrongParent = await get();

      expect(wrongParent.errorCode, 'invalid-conversation-data');

      gateway.parent = _makeConversation();

      changeSession('test-outsider');

      final denied = await list();

      expect(denied.errorCode, 'permission-denied');

      expect(gateway.messageReads, 0);
      expect(gateway.pageReads, 0);
    });
  });

  // ==========================================
  // DIRECT MESSAGE RETRIEVAL
  // ==========================================

  group('MessageReader - Direct retrieval', () {
    test('MSV-39: Returns confirmed participant message', () async {
      gateway.message = _makeMessage(senderUid: _bobUid);

      final result = await get();

      expect(result.isSuccess, isTrue);
      expect(result.data, gateway.message);
      expect(result.data!.senderUid, _bobUid);

      expect(gateway.parentReads, 1);
      expect(gateway.messageReads, 1);

      expect(gateway.lastConversationId, _conversationId);

      expect(gateway.lastMessageId, _messageId);
    });

    test('MSV-40: Distinguishes message absence and denial', () async {
      gateway.message = null;

      final missing = await get();

      expect(missing.errorCode, 'message-not-found');

      gateway.messageError = const MessageOperationException(
        'permission-denied',
      );

      final denied = await get();

      expect(denied.errorCode, 'permission-denied');
      expect(denied.data, isNull);
    });

    test('MSV-41: Rejects inconsistent message records', () async {
      final invalidMessages = [
        _makeMessage(id: 'different-message'),
        _makeMessage(conversationId: _otherConversationId),
        _makeMessage(senderUid: 'test-outsider'),
      ];

      for (final message in invalidMessages) {
        gateway.message = message;

        final result = await get();

        expect(result.errorCode, 'invalid-message-data');

        expect(result.data, isNull);
      }
    });
  });

  // ==========================================
  // MESSAGE HISTORY PAGINATION
  // ==========================================

  group('MessageReader - Pagination', () {
    test('MSV-42: Returns confirmed empty history', () async {
      final result = await list();

      expect(result.isSuccess, isTrue);
      expect(result.data!.isEmpty, isTrue);
      expect(result.data!.mayHaveMore, isFalse);
      expect(result.data!.nextCursor, isNull);

      expect(result.data!.conversationId, _conversationId);

      expect(gateway.lastAnchor, isNull);
    });

    test('MSV-43: Paginates 51 messages using issued cursor', () async {
      final messages = _generateMessages(51);

      final anchor = Object();

      gateway.page = (messages: messages.take(50).toList(), nextAnchor: anchor);

      final first = await list();

      expect(first.isSuccess, isTrue);
      expect(first.data!.messages.length, 50);
      expect(first.data!.mayHaveMore, isTrue);

      gateway.page = (messages: [messages.last], nextAnchor: null);

      final second = await list(after: first.data!.nextCursor);

      expect(second.isSuccess, isTrue);
      expect(second.data!.messages.single, messages.last);
      expect(second.data!.mayHaveMore, isFalse);

      expect(gateway.lastAnchor, same(anchor));

      final combined = [...first.data!.messages, ...second.data!.messages];

      expect(combined, messages);

      expect(combined.map((message) => message.id).toSet().length, 51);
    });

    test('MSV-44: Rejects malformed pagination batches', () async {
      final invalidBatches = <MessageReadBatch>[
        (messages: _generateMessages(51), nextAnchor: Object()),
        (messages: _generateMessages(50), nextAnchor: null),
        (messages: [_makeMessage()], nextAnchor: Object()),
      ];

      for (final batch in invalidBatches) {
        gateway.page = batch;

        final result = await list();

        expect(result.errorCode, 'invalid-message-data');

        expect(result.data, isNull);
      }
    });

    test('MSV-45: Rejects mixed history and invalid sender', () async {
      final invalidMessages = [
        _makeMessage(conversationId: _otherConversationId),
        _makeMessage(senderUid: 'test-outsider'),
      ];

      for (final message in invalidMessages) {
        gateway.page = (messages: [message], nextAnchor: null);

        final result = await list();

        expect(result.errorCode, 'invalid-message-data');
      }
    });

    test('MSV-46: Rejects invalid ordering and overlapping boundary', () async {
      final messages = _generateMessages(51);

      gateway.page = (messages: [messages[1], messages[0]], nextAnchor: null);

      final unordered = await list();

      expect(unordered.errorCode, 'invalid-message-data');

      gateway.page = (messages: [messages[0], messages[0]], nextAnchor: null);

      final duplicate = await list();

      expect(duplicate.errorCode, 'invalid-message-data');

      final cursor = await issueCursor();

      gateway.page = (messages: [messages[49], messages[50]], nextAnchor: null);

      final overlapping = await list(after: cursor);

      expect(overlapping.errorCode, 'invalid-message-data');
    });

    test(
      'MSV-47: Rejects fabricated foreign and cross-conversation cursors',
      () async {
        final cursor = await issueCursor();

        final readsBefore = gateway.parentReads;

        final fabricated = await list(after: const _FakeCursor());

        final crossConversation = await list(
          conversationId: _otherConversationId,
          after: cursor,
        );

        expect(fabricated.errorCode, 'invalid-message-cursor');

        expect(crossConversation.errorCode, 'invalid-message-cursor');

        final foreignReader = MessageReader(
          gateway: gateway,
          currentUid: () => currentUid,
          authChanges: authChanges.stream,
        );

        try {
          final foreign = await foreignReader.listMessages(
            conversationId: _conversationId,
            after: cursor,
          );

          expect(foreign.errorCode, 'invalid-message-cursor');
        } finally {
          await foreignReader.close();
        }

        expect(gateway.parentReads, readsBefore);
      },
    );

    test(
      'MSV-48: Invalidates cursor after same-account reauthentication',
      () async {
        final cursor = await issueCursor();

        changeSession(null);
        changeSession(_aliceUid);

        final stale = await list(after: cursor);

        expect(stale.errorCode, 'invalid-message-cursor');

        gateway.page = (messages: <Message>[], nextAnchor: null);

        final fresh = await list();

        expect(fresh.isSuccess, isTrue);
      },
    );
  });

  // ==========================================
  // AUTHENTICATION SESSION RELIABILITY
  // ==========================================

  group('MessageReader - Session reliability', () {
    test('MSV-49: Suppresses pending read after account change', () async {
      final completer = Completer<Message?>();

      gateway.pendingMessage = completer;

      final pending = get();

      await flushEvents();

      expect(gateway.messageReads, 1);

      changeSession(_bobUid);

      completer.complete(_makeMessage());

      final result = await pending;

      expect(result.errorCode, 'session-changed');
      expect(result.data, isNull);
    });

    test('MSV-50: Rejects operations after auth failure or disposal', () async {
      authChanges.addError(StateError('Synthetic authentication error'));

      final failed = await get();

      expect(failed.errorCode, 'session-changed');

      await reader.close();

      expect(reader.isClosed, isTrue);

      await reader.close();

      final closed = await list();

      expect(closed.errorCode, 'session-changed');
      expect(closed.data, isNull);

      expect(gateway.parentReads, 0);
    });
  });

  // ==========================================
  // REAL-TIME MESSAGE OBSERVATION
  // ==========================================

  group('MessageReader - Live observation', () {
    test(
      'MSV-51: Rejects unauthorized observation before subscription',
      () async {
        changeSession(null);

        final unauthenticated = await watch().toList().timeout(
          observationTimeout,
        );

        expect(unauthenticated.length, 1);

        expect(unauthenticated.single.errorCode, 'unauthenticated');

        changeSession(_aliceUid);

        final invalid = await watch(conversationId: 'invalid-conversation')
            .toList()
            .timeout(observationTimeout);

        expect(invalid.single.errorCode, 'invalid-conversation-id');

        changeSession('test-outsider');

        final denied = await watch().toList().timeout(observationTimeout);

        expect(denied.single.errorCode, 'permission-denied');

        expect(gateway.watchCalls, 0);
      },
    );

    test('MSV-52: Emits successive confirmed message pages', () async {
      final iterator = StreamIterator(watch());

      try {
        final initial = nextResult(iterator);

        await flushEvents();

        expect(gateway.watchCalls, 1);

        gateway.emit([]);

        final empty = await initial;

        expect(empty.isSuccess, isTrue);
        expect(empty.data!.isEmpty, isTrue);

        final outgoing = _makeMessage();

        final incoming = _makeMessage(
          id: 'message-002',
          senderUid: _bobUid,
          createdAt: _timestamp.add(const Duration(seconds: 1)),
        );

        final first = nextResult(iterator);

        gateway.emit([outgoing]);

        expect((await first).data!.messages, [outgoing]);

        final second = nextResult(iterator);

        gateway.emit([incoming, outgoing]);

        final updated = await second;

        expect(updated.isSuccess, isTrue);

        expect(updated.data!.messages, [incoming, outgoing]);

        expect(updated.data!.messages.first.senderUid, _bobUid);

        expect(gateway.watchCalls, 1);
      } finally {
        await iterator.cancel();
      }
    });

    test('MSV-53: Supports pagination from a live window', () async {
      final messages = _generateMessages(51);

      final anchor = Object();

      final iterator = StreamIterator(watch());

      try {
        final pending = nextResult(iterator);

        await flushEvents();

        gateway.emit(messages.take(50).toList(), anchor: anchor);

        final observed = await pending;

        expect(observed.isSuccess, isTrue);

        expect(observed.data!.messages.length, 50);

        expect(observed.data!.mayHaveMore, isTrue);

        gateway.page = (messages: [messages.last], nextAnchor: null);

        final older = await list(after: observed.data!.nextCursor);

        expect(older.isSuccess, isTrue);

        expect(older.data!.messages.single, messages.last);

        expect(gateway.lastAnchor, same(anchor));
      } finally {
        await iterator.cancel();
      }
    });

    test('MSV-54: Rejects invalid observed message records', () async {
      final iterator = StreamIterator(watch());

      try {
        final pending = nextResult(iterator);

        await flushEvents();

        gateway.emit([_makeMessage(senderUid: 'test-outsider')]);

        final result = await pending;

        expect(result.errorCode, 'invalid-message-data');

        expect(result.data, isNull);

        await expectEnded(iterator);

        expect(gateway.watchCancellations, 1);
      } finally {
        await iterator.cancel();
      }
    });

    test('MSV-55: Converts observation errors into typed failures', () async {
      final iterator = StreamIterator(watch());

      try {
        final pending = nextResult(iterator);

        await flushEvents();

        gateway.live.addError(
          const MessageOperationException('permission-denied'),
        );

        final failure = await pending;

        expect(failure.isFailure, isTrue);

        expect(failure.errorCode, 'permission-denied');

        expect(failure.data, isNull);

        await expectEnded(iterator);
      } finally {
        await iterator.cancel();
      }
    });

    test('MSV-56: Terminates silent observation after sign-out', () async {
      final iterator = StreamIterator(watch());

      try {
        final initial = nextResult(iterator);

        await flushEvents();

        gateway.emit([_makeMessage()]);

        expect((await initial).isSuccess, isTrue);

        final terminal = nextResult(iterator);

        changeSession(null);

        final result = await terminal;

        expect(result.errorCode, 'session-changed');
        expect(result.data, isNull);

        await expectEnded(iterator);

        expect(gateway.watchCancellations, 1);
      } finally {
        await iterator.cancel();
      }
    });

    test('MSV-57: Terminates active observation when reader closes', () async {
      final iterator = StreamIterator(watch());

      try {
        final initial = nextResult(iterator);

        await flushEvents();

        gateway.emit([]);

        expect((await initial).isSuccess, isTrue);

        final terminal = nextResult(iterator);

        await reader.close();

        expect(reader.isClosed, isTrue);

        expect((await terminal).errorCode, 'session-changed');

        await expectEnded(iterator);

        expect(gateway.watchCancellations, 1);

        await reader.close();
      } finally {
        await iterator.cancel();
      }
    });

    test(
      'MSV-58: Cancels observation during membership verification',
      () async {
        final completer = Completer<Conversation?>();

        gateway.pendingParent = completer;

        final events = <MessagingResult<MessagePage>>[];

        final subscription = watch().listen(events.add);

        try {
          await flushEvents();

          expect(gateway.parentReads, 1);
          expect(gateway.watchCalls, 0);

          await subscription.cancel();

          completer.complete(_makeConversation());

          await flushEvents();

          expect(gateway.watchCalls, 0);
          expect(events, isEmpty);
        } finally {
          if (!completer.isCompleted) {
            completer.complete(_makeConversation());
          }

          await subscription.cancel();
        }
      },
    );

    test('MSV-59: Releases listener and permits fresh observation', () async {
      final first = StreamIterator(watch());

      try {
        final initial = nextResult(first);

        await flushEvents();

        gateway.emit([]);

        expect((await initial).isSuccess, isTrue);

        await first.cancel();

        expect(gateway.watchCancellations, 1);

        final second = StreamIterator(watch());

        try {
          final pending = nextResult(second);

          await flushEvents();

          expect(gateway.watchCalls, 2);

          gateway.emit([_makeMessage()]);

          final result = await pending;

          expect(result.isSuccess, isTrue);
          expect(result.data!.messages.length, 1);
        } finally {
          await second.cancel();
        }

        expect(gateway.watchCancellations, 2);
      } finally {
        await first.cancel();
      }
    });

    test(
      'MSV-60: Suppresses queued messages after session invalidation',
      () async {
        final iterator = StreamIterator(watch());

        try {
          final initial = nextResult(iterator);

          await flushEvents();

          gateway.emit([]);

          expect((await initial).isSuccess, isTrue);

          // Queue a success while the iterator is paused.
          gateway.emit([_makeMessage()]);

          changeSession(null);
          changeSession(_aliceUid);

          final terminal = await nextResult(iterator);

          expect(terminal.errorCode, 'session-changed');

          expect(terminal.data, isNull);

          await expectEnded(iterator);
        } finally {
          await iterator.cancel();
        }
      },
    );

    test(
      'MSV-61: Treats unexpected upstream termination as unavailable',
      () async {
        final iterator = StreamIterator(watch());

        try {
          final initial = nextResult(iterator);

          await flushEvents();

          gateway.emit([]);

          expect((await initial).isSuccess, isTrue);

          final pending = nextResult(iterator);

          await gateway.live.close();

          final failure = await pending;

          expect(failure.errorCode, 'unavailable');
          expect(failure.data, isNull);

          await expectEnded(iterator);
        } finally {
          await iterator.cancel();
        }
      },
    );
  });
}
