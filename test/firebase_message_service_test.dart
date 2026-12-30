import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/services/firebase_message_service.dart';
import 'package:project_sentry_mobile_app/services/message_reader.dart';
import 'package:project_sentry_mobile_app/services/message_sender.dart';
import 'package:project_sentry_mobile_app/services/message_service.dart';

const _aliceUid = 'test-alice';
const _bobUid = 'test-bob';

const _aliceId = 'SNT-ABCD-EFGH-JKLM';
const _bobId = 'SNT-NPQR-STUV-WXYZ';

const _messageId = 'message-001';
const _messageText = 'Test message';

final _conversationId = Conversation.canonicalId(_aliceId, _bobId);

final _timestamp = DateTime.utc(2026, 12, 30, 8);

Conversation _makeConversation() {
  return Conversation(
    id: _conversationId,
    participantUids: const [_aliceUid, _bobUid],
    participantSentryIds: const [_aliceId, _bobId],
    createdBy: _aliceUid,
    createdAt: _timestamp,
    updatedAt: _timestamp,
    lastMessageId: null,
  );
}

Message _makeMessage({
  String id = _messageId,
  String senderUid = _aliceUid,
  String text = _messageText,
}) {
  return Message(
    id: id,
    conversationId: _conversationId,
    senderUid: senderUid,
    text: text,
    type: Message.textType,
    createdAt: _timestamp,
  );
}

/// Shared in-memory persistence double.
///
/// Tests service composition and lifecycle behaviour,
/// not actual Firestore security rule execution.
final class _FakeMessageGateway
    implements MessageSendGateway, MessageReadGateway {
  Conversation? parent = _makeConversation();

  final persisted = <String, Message>{};

  final observers = <StreamController<MessageReadBatch>>[];

  Completer<Conversation?>? pendingParent;

  Completer<Message?>? pendingRead;

  Completer<void>? pendingCommit;

  void Function()? onCommit;

  int parentReads = 0;
  int messageReads = 0;
  int pageReads = 0;

  int writeAttempts = 0;

  int watchCalls = 0;
  int watchCancellations = 0;

  @override
  Future<Conversation?> readConversation({
    required String conversationId,
  }) async {
    parentReads++;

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

    final pending = pendingRead;

    if (pending != null) {
      return pending.future;
    }

    return persisted[messageId];
  }

  @override
  Future<void> commitMessage({
    required String conversationId,
    required String messageId,
    required String senderUid,
    required String text,
  }) async {
    writeAttempts++;

    final pending = pendingCommit;

    if (pending != null) {
      await pending.future;
    }

    if (persisted.containsKey(messageId)) {
      throw const MessageOperationException('permission-denied');
    }

    persisted[messageId] = _makeMessage(
      id: messageId,
      senderUid: senderUid,
      text: text,
    );

    onCommit?.call();
  }

  List<Message> _orderedMessages() {
    final messages = persisted.values.toList();

    messages.sort((first, second) {
      final timestampOrder = second.createdAt.compareTo(first.createdAt);

      if (timestampOrder != 0) {
        return timestampOrder;
      }

      return second.id.compareTo(first.id);
    });

    return messages;
  }

  @override
  Future<MessageReadBatch> readPage({
    required String conversationId,
    Object? after,
  }) async {
    pageReads++;

    return (messages: _orderedMessages(), nextAnchor: null);
  }

  @override
  Stream<MessageReadBatch> watchPages({required String conversationId}) {
    watchCalls++;

    final controller = StreamController<MessageReadBatch>(
      onCancel: () {
        watchCancellations++;
      },
    );

    observers.add(controller);

    return controller.stream;
  }

  void emitHistory() {
    for (final controller in observers) {
      if (!controller.isClosed && controller.hasListener) {
        controller.add((messages: _orderedMessages(), nextAnchor: null));
      }
    }
  }

  Future<void> close() async {
    for (final controller in observers) {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
  }
}

void main() {
  late _FakeMessageGateway gateway;

  late StreamController<String?> authChanges;

  late FirebaseMessageService service;

  String? currentUid;

  const observationTimeout = Duration(seconds: 5);

  void changeSession(String? uid) {
    currentUid = uid;

    authChanges.add(uid);
  }

  Future<void> flushEvents() {
    return Future<void>.delayed(Duration.zero);
  }

  Future<MessagingResult<Message>> send({
    String messageId = _messageId,
    String text = _messageText,
  }) {
    return service.sendTextMessage(
      conversationId: _conversationId,
      messageId: messageId,
      text: text,
    );
  }

  Future<MessagingResult<Message>> get({String messageId = _messageId}) {
    return service.getMessage(
      conversationId: _conversationId,
      messageId: messageId,
    );
  }

  Future<MessagingResult<MessagePage>> list() {
    return service.listMessages(conversationId: _conversationId);
  }

  Stream<MessagingResult<MessagePage>> watch() {
    return service.watchMessages(conversationId: _conversationId);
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
    gateway = _FakeMessageGateway();

    currentUid = _aliceUid;

    authChanges = StreamController<String?>.broadcast(sync: true);

    service = FirebaseMessageService.withGateways(
      sendGateway: gateway,
      readGateway: gateway,
      currentUid: () => currentUid,
      authChanges: authChanges.stream,
    );
  });

  tearDown(() async {
    await service.close().timeout(observationTimeout);

    await gateway.close();

    if (!authChanges.isClosed) {
      await authChanges.close();
    }
  });

  // ==========================================
  // SERVICE COMPOSITION
  // ==========================================

  group('FirebaseMessageService - Composition', () {
    test('MSV-62: Composes all four message operations', () async {
      final MessageService contract = service;

      final sent = await contract.sendTextMessage(
        conversationId: _conversationId,
        messageId: _messageId,
        text: _messageText,
      );

      expect(sent.isSuccess, isTrue, reason: sent.message);

      final retrieved = await contract.getMessage(
        conversationId: _conversationId,
        messageId: _messageId,
      );

      expect(retrieved.data, sent.data);

      final history = await contract.listMessages(
        conversationId: _conversationId,
      );

      expect(history.isSuccess, isTrue);

      expect(history.data!.messages.single, sent.data);

      final iterator = StreamIterator(
        contract.watchMessages(conversationId: _conversationId),
      );

      try {
        final pending = nextResult(iterator);

        await flushEvents();

        gateway.emitHistory();

        final observed = await pending;

        expect(observed.isSuccess, isTrue);

        expect(observed.data!.messages.single, sent.data);
      } finally {
        await iterator.cancel();
      }

      expect(gateway.writeAttempts, 1);
      expect(gateway.watchCalls, 1);
    });

    test('MSV-63: Rejects all unauthenticated operations', () async {
      changeSession(null);

      final sent = await send();

      final retrieved = await get();

      final history = await list();

      final observed = await watch().first.timeout(observationTimeout);

      expect(sent.errorCode, 'unauthenticated');
      expect(retrieved.errorCode, 'unauthenticated');
      expect(history.errorCode, 'unauthenticated');
      expect(observed.errorCode, 'unauthenticated');

      expect(sent.data, isNull);
      expect(retrieved.data, isNull);
      expect(history.data, isNull);
      expect(observed.data, isNull);

      expect(gateway.parentReads, 0);
      expect(gateway.writeAttempts, 0);
      expect(gateway.watchCalls, 0);
    });
  });

  // ==========================================
  // DUPLICATE PREVENTION
  // ==========================================

  group('FirebaseMessageService - Duplicate prevention', () {
    test('MSV-64: Preserves stable-ID reuse and conflict rejection', () async {
      final original = await send();

      expect(original.isSuccess, isTrue);

      final retry = await send();

      expect(retry.isSuccess, isTrue);
      expect(retry.data, original.data);

      final conflict = await send(text: 'Conflicting replacement text');

      expect(conflict.errorCode, 'message-id-conflict');

      expect(conflict.data, isNull);

      expect(gateway.writeAttempts, 1);

      expect(gateway.persisted.length, 1);

      expect(gateway.persisted[_messageId], original.data);
    });

    test('MSV-65: Rejects simultaneous sends using the same ID', () async {
      final gate = Completer<void>();

      gateway.pendingCommit = gate;

      final first = send();

      try {
        await flushEvents();

        expect(gateway.writeAttempts, 1);

        final duplicate = await send();

        expect(duplicate.errorCode, 'operation-in-progress');

        expect(duplicate.data, isNull);

        expect(gateway.writeAttempts, 1);
      } finally {
        if (!gate.isCompleted) {
          gate.complete();
        }
      }

      final confirmed = await first;

      expect(confirmed.isSuccess, isTrue);

      // Once the original operation finishes, a
      // subsequent matching retry can reconcile.
      final retry = await send();

      expect(retry.isSuccess, isTrue);
      expect(retry.data, confirmed.data);

      expect(gateway.writeAttempts, 1);
      expect(gateway.persisted.length, 1);
    });

    test('MSV-66: Permits concurrent sends with distinct IDs', () async {
      final gate = Completer<void>();

      gateway.pendingCommit = gate;

      final first = send();

      final second = send(
        messageId: 'message-002',
        text: 'Another logical message',
      );

      try {
        await flushEvents();

        expect(gateway.writeAttempts, 2);
      } finally {
        if (!gate.isCompleted) {
          gate.complete();
        }
      }

      final results = await Future.wait([first, second]);

      expect(results.every((result) => result.isSuccess), isTrue);

      expect(gateway.persisted.length, 2);

      expect(results.map((result) => result.data!.id).toSet(), {
        _messageId,
        'message-002',
      });
    });
  });

  // ==========================================
  // AUTHENTICATION SESSION ISOLATION
  // ==========================================

  group('FirebaseMessageService - Session isolation', () {
    test('MSV-67: Suppresses pending retrieval after account change', () async {
      final gate = Completer<Message?>();

      gateway.pendingRead = gate;

      final pending = get();

      await flushEvents();

      expect(gateway.messageReads, 1);

      changeSession(_bobUid);

      gate.complete(_makeMessage());

      final result = await pending;

      expect(result.errorCode, 'session-changed');
      expect(result.data, isNull);
    });

    test(
      'MSV-68: Prevents writes after same-account reauthentication',
      () async {
        final gate = Completer<Conversation?>();

        gateway.pendingParent = gate;

        final pending = send();

        await flushEvents();

        expect(gateway.parentReads, 1);

        changeSession(null);
        changeSession(_aliceUid);

        gate.complete(_makeConversation());

        final result = await pending;

        expect(result.errorCode, 'session-changed');
        expect(result.data, isNull);

        expect(gateway.writeAttempts, 0);

        gateway.pendingParent = null;

        final fresh = await send();

        expect(fresh.isSuccess, isTrue);
        expect(gateway.writeAttempts, 1);
      },
    );

    test(
      'MSV-69: Suppresses result after a committed session transition',
      () async {
        gateway.onCommit = () {
          changeSession(_bobUid);
        };

        final result = await send();

        expect(result.errorCode, 'session-changed');
        expect(result.data, isNull);

        // A committed write cannot be reversed by
        // invalidating the originating service session.
        expect(gateway.persisted.length, 1);
        expect(gateway.writeAttempts, 1);

        expect(gateway.persisted[_messageId]!.senderUid, _aliceUid);
      },
    );
  });

  // ==========================================
  // AUTHENTICATION SOURCE RELIABILITY
  // ==========================================

  group('FirebaseMessageService - Authentication reliability', () {
    test(
      'MSV-70: Fails closed after authentication observation error',
      () async {
        final iterator = StreamIterator(watch());

        try {
          final initial = nextResult(iterator);

          await flushEvents();

          gateway.emitHistory();

          expect((await initial).isSuccess, isTrue);

          final terminal = nextResult(iterator);

          authChanges.addError(StateError('Synthetic authentication error'));

          final failure = await terminal;

          expect(failure.errorCode, 'session-changed');
          expect(failure.data, isNull);

          await expectEnded(iterator);

          expect((await send()).errorCode, 'session-changed');

          expect((await get()).errorCode, 'session-changed');

          expect((await list()).errorCode, 'session-changed');

          expect((await watch().first).errorCode, 'session-changed');

          expect(gateway.writeAttempts, 0);
        } finally {
          await iterator.cancel();
        }
      },
    );

    test(
      'MSV-71: Invalidates service after authentication stream ends',
      () async {
        await authChanges.close();

        final sent = await send();

        final retrieved = await get();

        final history = await list();

        final observed = await watch().first;

        expect(sent.errorCode, 'session-changed');
        expect(retrieved.errorCode, 'session-changed');
        expect(history.errorCode, 'session-changed');
        expect(observed.errorCode, 'session-changed');

        expect(gateway.parentReads, 0);
        expect(gateway.writeAttempts, 0);
        expect(gateway.watchCalls, 0);
      },
    );
  });

  // ==========================================
  // SERVICE AND SUBSCRIPTION LIFECYCLE
  // ==========================================

  group('FirebaseMessageService - Lifecycle', () {
    test('MSV-72: Closes observations and invalidates pending sends', () async {
      final iterator = StreamIterator(watch());

      final gate = Completer<Conversation?>();

      try {
        final initial = nextResult(iterator);

        await flushEvents();

        gateway.emitHistory();

        expect((await initial).isSuccess, isTrue);

        gateway.pendingParent = gate;

        final pendingSend = send();

        await flushEvents();

        final terminal = nextResult(iterator);

        final firstClose = service.close();

        final secondClose = service.close();

        expect(firstClose, same(secondClose));

        await firstClose.timeout(observationTimeout);

        expect(service.isClosed, isTrue);

        final failure = await terminal;

        expect(failure.errorCode, 'session-changed');

        await expectEnded(iterator);

        gate.complete(_makeConversation());

        final result = await pendingSend;

        expect(result.errorCode, 'session-changed');
        expect(result.data, isNull);

        expect(gateway.writeAttempts, 0);
        expect(gateway.watchCancellations, 1);

        final afterClose = await send();

        expect(afterClose.errorCode, 'session-changed');
      } finally {
        if (!gate.isCompleted) {
          gate.complete(_makeConversation());
        }

        await iterator.cancel();
      }
    });

    test('MSV-73: Manages independent observation subscriptions', () async {
      final first = StreamIterator(watch());

      final second = StreamIterator(watch());

      try {
        final firstInitial = nextResult(first);

        final secondInitial = nextResult(second);

        await flushEvents();

        expect(gateway.watchCalls, 2);

        gateway.emitHistory();

        expect((await firstInitial).isSuccess, isTrue);

        expect((await secondInitial).isSuccess, isTrue);

        await first.cancel();

        expect(gateway.watchCancellations, 1);

        gateway.persisted[_messageId] = _makeMessage();

        final updated = nextResult(second);

        gateway.emitHistory();

        final result = await updated;

        expect(result.isSuccess, isTrue);

        expect(result.data!.messages.single.id, _messageId);

        await second.cancel();

        expect(gateway.watchCancellations, 2);
      } finally {
        await first.cancel();
        await second.cancel();
      }
    });
  });
}
