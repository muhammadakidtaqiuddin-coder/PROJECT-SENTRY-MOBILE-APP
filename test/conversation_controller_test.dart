import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/providers/conversation_controller.dart';
import 'package:project_sentry_mobile_app/services/conversation_service.dart';

const _aliceUid = 'test-alice';
const _bobUid = 'test-bob';

const _aliceId = 'SNT-ABCD-EFGH-JKLM';
const _bobId = 'SNT-NPQR-STUV-WXYZ';

final _timestamp = DateTime.utc(2027, 1, 1, 1);

Conversation _conversation({
  String ownerUid = _aliceUid,
  String ownerId = _aliceId,
  String peerUid = _bobUid,
  String peerId = _bobId,
  DateTime? timestamp,
}) {
  final ownerFirst = ownerId.compareTo(peerId) < 0;

  final time = timestamp ?? _timestamp;

  return Conversation(
    id: Conversation.canonicalId(ownerId, peerId),
    participantUids: ownerFirst ? [ownerUid, peerUid] : [peerUid, ownerUid],
    participantSentryIds: ownerFirst ? [ownerId, peerId] : [peerId, ownerId],
    createdBy: ownerUid,
    createdAt: time,
    updatedAt: time,
    lastMessageId: null,
  );
}

List<Conversation> _generateConversations(int count) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  return List.generate(count, (index) {
    final first = alphabet[index ~/ alphabet.length];

    final second = alphabet[index % alphabet.length];

    return _conversation(
      peerUid: 'test-peer-$index',
      peerId: 'SNT-2345-6789-AB$first$second',
      timestamp: _timestamp.subtract(Duration(seconds: index)),
    );
  });
}

final class _Cursor implements ConversationCursor {
  const _Cursor();
}

final class _FakeConversationService implements ConversationService {
  final observers = <StreamController<MessagingResult<ConversationPage>>>[];

  MessagingResult<Conversation> initializationResult =
      MessagingResult<Conversation>.success(_conversation());

  MessagingResult<ConversationPage> pageResult =
      MessagingResult<ConversationPage>.success(
        ConversationPage(conversations: []),
      );

  Completer<MessagingResult<Conversation>>? pendingInitialization;

  Completer<MessagingResult<ConversationPage>>? pendingPage;

  int watchCalls = 0;
  int watchCancellations = 0;

  int initializationCalls = 0;
  int pageCalls = 0;

  String? lastSentryId;

  ConversationCursor? lastCursor;

  @override
  Future<MessagingResult<Conversation>> getOrCreateDirectConversation({
    required String sentryId,
  }) async {
    initializationCalls++;

    lastSentryId = sentryId;

    final pending = pendingInitialization;

    if (pending != null) {
      return pending.future;
    }

    return initializationResult;
  }

  @override
  Future<MessagingResult<Conversation>> getConversation({
    required String conversationId,
  }) async {
    return initializationResult;
  }

  @override
  Future<MessagingResult<ConversationPage>> listConversations({
    ConversationCursor? after,
  }) async {
    pageCalls++;

    lastCursor = after;

    final pending = pendingPage;

    if (pending != null) {
      return pending.future;
    }

    return pageResult;
  }

  @override
  Stream<MessagingResult<ConversationPage>> watchConversations() {
    watchCalls++;

    final observer =
        StreamController<MessagingResult<ConversationPage>>.broadcast(
          sync: true,
          onCancel: () {
            watchCancellations++;
          },
        );

    observers.add(observer);

    return observer.stream;
  }

  void emit(List<Conversation> records, {ConversationCursor? cursor}) {
    observers.last.add(
      MessagingResult<ConversationPage>.success(
        ConversationPage(conversations: records, nextCursor: cursor),
      ),
    );
  }

  void emitFailure(String code) {
    observers.last.add(MessagingResult<ConversationPage>.failure(code));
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
  late _FakeConversationService service;

  late ConversationController controller;

  Future<void> flushEvents() {
    return Future<void>.delayed(Duration.zero);
  }

  Future<void> activate([String uid = _aliceUid]) async {
    controller.activateSession(uid);

    await flushEvents();
  }

  Future<MessagingResult<Conversation>> initialize() {
    return controller.getOrCreateConversation(sentryId: _bobId);
  }

  setUp(() {
    service = _FakeConversationService();

    controller = ConversationController(service);
  });

  tearDown(() async {
    controller.dispose();

    await service.close();
  });

  // ==========================================
  // REACTIVE CONVERSATION STATE
  // ==========================================

  group('ConversationController - Observation', () {
    test('MCT-19: Activates session and observes empty state', () async {
      expect(controller.activeUid, isNull);
      expect(controller.state.isIdle, isTrue);

      controller.activateSession(_aliceUid);

      expect(controller.activeUid, _aliceUid);
      expect(controller.state.isLoading, isTrue);

      await flushEvents();

      expect(service.watchCalls, 1);

      service.emit([]);

      expect(controller.state.isReady, isTrue);
      expect(controller.state.isEmpty, isTrue);

      await activate();

      expect(service.watchCalls, 1);
    });

    test('MCT-20: Publishes validated immutable conversations', () async {
      await activate();

      final records = _generateConversations(3);

      service.emit(records);

      expect(controller.state.items, records);

      expect(() => controller.state.items.clear(), throwsUnsupportedError);

      service.emit([records[1], records[0]]);

      expect(controller.state.isFailed, isTrue);

      expect(controller.state.errorCode, 'invalid-conversation-data');

      expect(controller.state.items, isEmpty);

      await controller.refresh();

      final unrelated = _conversation(
        ownerUid: 'test-outsider',
        ownerId: 'SNT-2345-6789-ABCD',
      );

      service.emit([unrelated]);

      expect(controller.state.isFailed, isTrue);

      expect(controller.state.errorCode, 'invalid-conversation-data');
    });

    test('MCT-21: Refresh replaces observation subscription', () async {
      await activate();

      service.emit([_conversation()]);

      final previous = service.observers.last;

      final refreshing = controller.refresh();

      expect(controller.state.isLoading, isTrue);
      expect(controller.state.items, isEmpty);

      await refreshing;

      expect(service.watchCalls, 2);
      expect(service.watchCancellations, 1);

      previous.add(
        MessagingResult<ConversationPage>.success(
          ConversationPage(conversations: [_conversation()]),
        ),
      );

      expect(controller.state.isLoading, isTrue);

      service.emit([]);

      expect(controller.state.isEmpty, isTrue);
    });

    test('MCT-22: Clears confirmed state on terminal failure', () async {
      await activate();

      service.emit([_conversation()]);

      service.emitFailure('permission-denied');

      expect(controller.state.isFailed, isTrue);
      expect(controller.state.items, isEmpty);

      expect(controller.state.errorCode, 'permission-denied');

      expect(controller.state.canLoadMore, isFalse);

      await controller.refresh();

      service.observers.last.addError(StateError('Synthetic stream error'));

      expect(controller.state.isFailed, isTrue);

      expect(controller.state.errorCode, 'unknown');
    });
  });

  // ==========================================
  // PAGINATION
  // ==========================================

  group('ConversationController - Pagination', () {
    test('MCT-23: Loads older confirmed conversations', () async {
      await activate();

      final records = _generateConversations(31);

      const cursor = _Cursor();

      service.emit(records.take(30).toList(), cursor: cursor);

      expect(controller.state.items.length, 30);
      expect(controller.state.canLoadMore, isTrue);

      service.pageResult = MessagingResult<ConversationPage>.success(
        ConversationPage(conversations: [records.last]),
      );

      await controller.loadMore();

      expect(service.lastCursor, same(cursor));

      expect(controller.state.items, records);

      expect(controller.state.mayHaveMore, isFalse);
      expect(controller.state.canLoadMore, isFalse);

      // An identical live snapshot must not
      // discard the previously loaded older page.
      service.emit(records.take(30).toList(), cursor: cursor);

      expect(controller.state.items.length, 31);
    });

    test('MCT-24: Rejects duplicate pagination requests', () async {
      await activate();

      final records = _generateConversations(31);

      service.emit(records.take(30).toList(), cursor: const _Cursor());

      final gate = Completer<MessagingResult<ConversationPage>>();

      service.pendingPage = gate;

      final pending = controller.loadMore();

      expect(controller.state.isLoadingMore, isTrue);

      await controller.loadMore();

      expect(service.pageCalls, 1);

      gate.complete(
        MessagingResult<ConversationPage>.success(
          ConversationPage(conversations: [records.last]),
        ),
      );

      await pending;

      expect(controller.state.items.length, 31);
      expect(controller.state.isLoadingMore, isFalse);
    });

    test('MCT-25: Preserves records after recoverable page failure', () async {
      await activate();

      final records = _generateConversations(31);

      service.emit(records.take(30).toList(), cursor: const _Cursor());

      service.pageResult = MessagingResult<ConversationPage>.failure(
        'unavailable',
      );

      await controller.loadMore();

      expect(controller.state.isReady, isTrue);
      expect(controller.state.items.length, 30);
      expect(controller.state.errorCode, 'unavailable');
      expect(controller.state.canLoadMore, isTrue);

      service.pageResult = MessagingResult<ConversationPage>.success(
        ConversationPage(conversations: [records[29]]),
      );

      await controller.loadMore();

      expect(controller.state.errorCode, 'invalid-conversation-data');

      expect(controller.state.items.length, 30);
    });

    test('MCT-26: Discards pagination after live-window change', () async {
      await activate();

      final records = _generateConversations(31);

      service.emit(records.take(30).toList(), cursor: const _Cursor());

      final gate = Completer<MessagingResult<ConversationPage>>();

      service.pendingPage = gate;

      final pending = controller.loadMore();

      final updated = records.skip(1).toList();

      service.emit(updated, cursor: const _Cursor());

      expect(controller.state.items, updated);
      expect(controller.state.isLoadingMore, isFalse);

      gate.complete(
        MessagingResult<ConversationPage>.success(
          ConversationPage(conversations: [records.last]),
        ),
      );

      await pending;

      expect(controller.state.items, updated);
      expect(controller.state.items.length, 30);
      expect(controller.state.hasError, isFalse);
    });
  });

  // ==========================================
  // AUTHENTICATION ISOLATION
  // ==========================================

  group('ConversationController - Session isolation', () {
    test('MCT-27: Clears account-specific state synchronously', () async {
      await activate();

      final records = _generateConversations(30);

      service.emit(records, cursor: const _Cursor());

      final previous = service.observers.last;

      final gate = Completer<MessagingResult<ConversationPage>>();

      service.pendingPage = gate;

      final pending = controller.loadMore();

      controller.activateSession(null);

      expect(controller.activeUid, isNull);
      expect(controller.state.isIdle, isTrue);
      expect(controller.state.items, isEmpty);

      gate.complete(
        MessagingResult<ConversationPage>.success(
          ConversationPage(conversations: []),
        ),
      );

      await pending;

      await activate(_bobUid);

      expect(controller.state.isLoading, isTrue);

      previous.add(
        MessagingResult<ConversationPage>.success(
          ConversationPage(conversations: [_conversation()]),
        ),
      );

      expect(controller.state.items, isEmpty);

      service.emit([]);

      expect(controller.activeUid, _bobUid);
      expect(controller.state.isEmpty, isTrue);
    });
  });

  // ==========================================
  // CONVERSATION INITIALIZATION
  // ==========================================

  group('ConversationController - Initialization', () {
    test('MCT-28: Returns typed initialization outcomes', () async {
      final unauthenticated = await initialize();

      expect(unauthenticated.errorCode, 'unauthenticated');

      expect(service.initializationCalls, 0);

      await activate();

      service.emit([]);

      final result = await initialize();

      expect(result.isSuccess, isTrue);
      expect(result.data, service.initializationResult.data);
      expect(service.lastSentryId, _bobId);

      expect(controller.isInitializingConversation, isFalse);

      // Initialization does not synthesize a list
      // entry before confirmed observation.
      expect(controller.state.items, isEmpty);

      service.emit([result.data!]);

      expect(controller.state.items, [result.data!]);

      service.initializationResult = MessagingResult<Conversation>.failure(
        'contact-required',
      );

      final rejected = await initialize();

      expect(rejected.errorCode, 'contact-required');
      expect(controller.state.items.length, 1);
    });

    test('MCT-29: Prevents concurrent initialization', () async {
      await activate();

      final gate = Completer<MessagingResult<Conversation>>();

      service.pendingInitialization = gate;

      final first = initialize();

      expect(controller.isInitializingConversation, isTrue);

      final second = await initialize();

      expect(second.errorCode, 'operation-in-progress');

      expect(service.initializationCalls, 1);

      gate.complete(MessagingResult<Conversation>.success(_conversation()));

      expect((await first).isSuccess, isTrue);

      expect(controller.isInitializingConversation, isFalse);
    });

    test('MCT-30: Suppresses initialization after reauthentication', () async {
      await activate();

      final gate = Completer<MessagingResult<Conversation>>();

      service.pendingInitialization = gate;

      final pending = initialize();

      controller.activateSession(null);

      await activate();

      final freshGate = Completer<MessagingResult<Conversation>>();

      service.pendingInitialization = freshGate;

      final fresh = initialize();

      gate.complete(MessagingResult<Conversation>.success(_conversation()));

      final stale = await pending;

      expect(stale.errorCode, 'session-changed');
      expect(stale.data, isNull);

      // An old operation must not unlock the
      // new session's initialization operation.
      expect(controller.isInitializingConversation, isTrue);

      freshGate.complete(
        MessagingResult<Conversation>.success(_conversation()),
      );

      expect((await fresh).isSuccess, isTrue);

      expect(controller.isInitializingConversation, isFalse);
    });
  });

  // ==========================================
  // CONTROLLER LIFECYCLE
  // ==========================================

  group('ConversationController - Lifecycle', () {
    test('MCT-31: Disposal invalidates outstanding operations', () async {
      await activate();

      var notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      final gate = Completer<MessagingResult<Conversation>>();

      service.pendingInitialization = gate;

      final pending = initialize();

      controller.dispose();

      final notificationsBefore = notifications;

      gate.complete(MessagingResult<Conversation>.success(_conversation()));

      final result = await pending;

      expect(result.errorCode, 'session-changed');

      expect(controller.activeUid, isNull);
      expect(controller.state.items, isEmpty);
      expect(controller.state.isIdle, isTrue);

      expect(notifications, notificationsBefore);

      expect(service.watchCancellations, 1);

      controller.dispose();
    });

    test('MCT-32: Handles unexpected observation termination', () async {
      await activate();

      service.emit([_conversation()]);

      await service.observers.last.close();

      expect(controller.state.isFailed, isTrue);

      expect(controller.state.errorCode, 'unavailable');

      expect(controller.state.items, isEmpty);

      await controller.refresh();

      service.emit([]);

      expect(controller.state.isReady, isTrue);
      expect(controller.state.isEmpty, isTrue);
      expect(service.watchCalls, 2);
    });
  });
}
