import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:project_sentry_mobile_app/core/utils/messaging_history.dart';
import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/providers/conversation_controller.dart';
import 'package:project_sentry_mobile_app/providers/message_controller.dart';
import 'package:project_sentry_mobile_app/services/conversation_service.dart';
import 'package:project_sentry_mobile_app/services/message_service.dart';

const _uid = 'test-alice';
const _peerUid = 'test-bob';
const _ownId = 'SNT-ABCD-EFGH-JKLM';
const _peerId = 'SNT-NPQR-STUV-WXYZ';
final _time = DateTime.utc(2027, 1, 1, 1);
final _parent = Conversation(
  id: Conversation.canonicalId(_ownId, _peerId),
  participantUids: const [_uid, _peerUid],
  participantSentryIds: const [_ownId, _peerId],
  createdBy: _uid,
  createdAt: _time,
  updatedAt: _time,
  lastMessageId: null,
);

List<int> _ranks(int newest, int count) =>
    List.generate(count, (index) => newest - index);

Message _message(int rank, {String text = 'Synthetic message'}) => Message(
  id: 'history-$rank',
  conversationId: _parent.id,
  senderUid: _uid,
  text: text,
  type: Message.textType,
  createdAt: _time.add(Duration(seconds: rank)),
);

List<Message> _messages(int newest, int count) =>
    _ranks(newest, count).map((rank) => _message(rank)).toList();

Conversation _conversation(int rank, {int? activityRank}) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final peerId =
      'SNT-2345-6789-AB${alphabet[rank ~/ alphabet.length]}${alphabet[rank % alphabet.length]}';
  final created = _time.add(Duration(seconds: rank));
  return Conversation(
    id: Conversation.canonicalId(_ownId, peerId),
    participantUids: ['test-peer-$rank', _uid],
    participantSentryIds: [peerId, _ownId],
    createdBy: _uid,
    createdAt: created,
    updatedAt: _time.add(Duration(seconds: activityRank ?? rank)),
    lastMessageId: activityRank == null ? null : 'updated-message',
  );
}

List<Conversation> _conversations(int newest, int count) =>
    _ranks(newest, count).map((rank) => _conversation(rank)).toList();

final class _MessageCursor implements MessageCursor {}

final class _ConversationCursor implements ConversationCursor {}

final class _Messages implements MessageService {
  final live = StreamController<MessagingResult<MessagePage>>.broadcast(
    sync: true,
  );
  MessagingResult<MessagePage>? next;
  Completer<MessagingResult<MessagePage>>? pending;
  MessageCursor? requestedCursor;

  void emit(List<Message> messages, MessageCursor? cursor) {
    live.add(
      MessagingResult<MessagePage>.success(
        MessagePage(
          conversationId: _parent.id,
          messages: messages,
          nextCursor: cursor,
        ),
      ),
    );
  }

  @override
  Stream<MessagingResult<MessagePage>> watchMessages({
    required String conversationId,
  }) => live.stream;

  @override
  Future<MessagingResult<MessagePage>> listMessages({
    required String conversationId,
    MessageCursor? after,
  }) async {
    requestedCursor = after;
    final gate = pending;
    if (gate != null) {
      return gate.future;
    }
    return next ?? MessagingResult<MessagePage>.failure('unknown');
  }

  @override
  Future<MessagingResult<Message>> getMessage({
    required String conversationId,
    required String messageId,
  }) async => MessagingResult<Message>.failure('message-not-found');

  @override
  Future<MessagingResult<Message>> sendTextMessage({
    required String conversationId,
    required String messageId,
    required String text,
  }) async => MessagingResult<Message>.failure('unknown');
}

MessagingResult<MessagePage> _messagePage(
  List<Message> records,
  MessageCursor? cursor,
) => MessagingResult<MessagePage>.success(
  MessagePage(
    conversationId: _parent.id,
    messages: records,
    nextCursor: cursor,
  ),
);

final class _Conversations implements ConversationService {
  final live = StreamController<MessagingResult<ConversationPage>>.broadcast(
    sync: true,
  );
  MessagingResult<ConversationPage>? next;
  ConversationCursor? requestedCursor;

  void emit(List<Conversation> records, ConversationCursor? cursor) {
    live.add(
      MessagingResult<ConversationPage>.success(
        ConversationPage(conversations: records, nextCursor: cursor),
      ),
    );
  }

  @override
  Stream<MessagingResult<ConversationPage>> watchConversations() => live.stream;

  @override
  Future<MessagingResult<ConversationPage>> listConversations({
    ConversationCursor? after,
  }) async {
    requestedCursor = after;
    return next ?? MessagingResult<ConversationPage>.failure('unknown');
  }

  @override
  Future<MessagingResult<Conversation>> getOrCreateDirectConversation({
    required String sentryId,
  }) async => MessagingResult<Conversation>.failure('unknown');

  @override
  Future<MessagingResult<Conversation>> getConversation({
    required String conversationId,
  }) async => MessagingResult<Conversation>.failure('unknown');
}

void main() {
  MessagingHistory<int, Object> history() => MessagingHistory<int, Object>(
    idOf: (item) => item.toString(),
    compare: (first, second) => second.compareTo(first),
    immutableRecords: true,
  );

  group('MessagingHistory', () {
    test('MCT-53: Preserves an overlapping immutable tail and its cursor', () {
      final h = history();
      final tail = Object();
      h.replaceHead([100, 99, 98], Object());
      h.append([97, 96], tail);
      expect(h.replaceHead([101, 100, 99], Object()), isTrue);
      expect(h.items, [101, 100, 99, 98, 97, 96]);
      expect(h.nextCursor, same(tail));
      expect(h.hasHistoryGap, isFalse);
      expect(h.replaceHead([101, 100, 99], Object()), isFalse);
      expect(h.nextCursor, same(tail));
      expect(() => h.items.clear(), throwsUnsupportedError);
    });

    test('MCT-54: Recovers a disconnected history through the new cursor', () {
      final h = history();
      h.replaceHead([20, 19, 18], Object());
      final newest = Object();
      h.replaceHead([40, 39, 38], newest);
      expect(h.items, [40, 39, 38]);
      expect(h.nextCursor, same(newest));
      expect(h.hasHistoryGap, isTrue);
      h.append(_ranks(37, 17), Object());
      expect(h.hasHistoryGap, isTrue);
      h.append([20, 19, 18], null);
      expect(h.items, _ranks(40, 23));
      expect(h.hasHistoryGap, isFalse);
      expect(h.nextCursor, isNull);
    });

    test(
      'MCT-55: Preserves an unresolved target across another live change',
      () {
        final h = history();
        h.replaceHead([20, 19, 18], Object());
        h.replaceHead([40, 39, 38], Object());
        final cursor = Object();
        h.append(_ranks(37, 7), cursor);
        h.replaceHead([41, 40, 39], Object());
        expect(h.items, _ranks(41, 11));
        expect(h.nextCursor, same(cursor));
        expect(h.hasHistoryGap, isTrue);
        h.append(_ranks(30, 13), Object());
        expect(h.hasHistoryGap, isFalse);
        expect(h.items, _ranks(41, 24));
        expect(h.nextCursor, isNotNull);
      },
    );

    test('MCT-56: Rejects invalid pages and immutable record changes', () {
      final h = MessagingHistory<({int id, int rank}), Object>(
        idOf: (item) => item.id.toString(),
        compare: (first, second) {
          final rank = second.rank.compareTo(first.rank);
          return rank == 0 ? second.id.compareTo(first.id) : rank;
        },
        immutableRecords: true,
      );
      const first = (id: 1, rank: 10);
      const second = (id: 2, rank: 9);
      final cursor = Object();
      h.replaceHead([first, second], cursor);
      expect(() => h.append([second], null), throwsFormatException);
      expect(() => h.append([(id: 3, rank: 11)], null), throwsFormatException);
      expect(
        () => h.replaceHead([(id: 1, rank: 12), second], cursor),
        throwsFormatException,
      );
      expect(h.items, [first, second]);
      expect(h.nextCursor, same(cursor));
      h.clear();
      expect(h.items, isEmpty);
      expect(h.nextCursor, isNull);
      expect(h.hasHistoryGap, isFalse);
    });
  });

  group('MessageController - Continuous history', () {
    late _Messages service;
    late MessageController controller;

    setUp(() async {
      service = _Messages();
      controller = MessageController(service);
      controller.activateSession(_uid);
      await controller.openConversation(_parent);
    });

    tearDown(() async {
      controller.dispose();
      await service.live.close();
    });

    test(
      'MCT-57: Keeps 100 loaded messages when a new message arrives',
      () async {
        final oldCursor = _MessageCursor();
        final tailCursor = _MessageCursor();
        service.emit(_messages(100, 50), oldCursor);
        service.next = _messagePage(_messages(50, 50), tailCursor);
        await controller.loadMore();
        expect(controller.state.items.length, 100);
        service.emit(_messages(101, 50), _MessageCursor());
        expect(controller.state.items, _messages(101, 101));
        expect(controller.state.hasHistoryGap, isFalse);
        service.next = _messagePage([], null);
        await controller.loadMore();
        expect(service.requestedCursor, same(tailCursor));
        expect(controller.state.items.length, 101);
        expect(controller.state.canLoadMore, isFalse);
      },
    );

    test(
      'MCT-58: Marks a disjoint window and ignores obsolete pagination',
      () async {
        service.emit(_messages(100, 50), _MessageCursor());
        final gate = Completer<MessagingResult<MessagePage>>();
        service.pending = gate;
        final stale = controller.loadMore();
        expect(controller.state.isLoadingMore, isTrue);
        final headCursor = _MessageCursor();
        service.emit(_messages(200, 50), headCursor);
        expect(controller.state.items, _messages(200, 50));
        expect(controller.state.hasHistoryGap, isTrue);
        expect(controller.state.isLoadingMore, isFalse);
        gate.complete(_messagePage(_messages(50, 50), _MessageCursor()));
        await stale;
        expect(controller.state.items.length, 50);
        expect(controller.state.hasHistoryGap, isTrue);
        service.pending = null;
        final bridgeCursor = _MessageCursor();
        service.next = _messagePage(_messages(150, 50), bridgeCursor);
        await controller.loadMore();
        expect(service.requestedCursor, same(headCursor));
        expect(controller.state.hasHistoryGap, isTrue);
        service.next = _messagePage(_messages(100, 50), _MessageCursor());
        await controller.loadMore();
        expect(service.requestedCursor, same(bridgeCursor));
        expect(controller.state.items, _messages(200, 150));
        expect(controller.state.hasHistoryGap, isFalse);
        expect(controller.state.mayHaveMore, isTrue);
      },
    );

    test('MCT-59: Clears a pending recovery target on sign-out', () {
      service.emit(_messages(100, 50), _MessageCursor());
      service.emit(_messages(200, 50), _MessageCursor());
      expect(controller.state.hasHistoryGap, isTrue);
      controller.activateSession(null);
      expect(controller.activeUid, isNull);
      expect(controller.state.isIdle, isTrue);
      expect(controller.state.items, isEmpty);
      expect(controller.state.hasHistoryGap, isFalse);
    });

    test('MCT-60: Rejects conflicting records for an already confirmed ID', () {
      service.emit([_message(1)], null);
      service.emit([_message(1, text: 'Conflicting text')], null);
      expect(controller.state.isFailed, isTrue);
      expect(controller.state.errorCode, 'invalid-message-data');
      expect(controller.state.items, isEmpty);
    });
  });

  group('ConversationController - Mutable history', () {
    late _Conversations service;
    late ConversationController controller;

    setUp(() async {
      service = _Conversations();
      controller = ConversationController(service);
      controller.activateSession(_uid);
      await Future<void>.delayed(Duration.zero);
    });

    tearDown(() async {
      controller.dispose();
      await service.live.close();
    });

    test('MCT-61: Rebases mutable conversations and avoids stale reordered records', () async {
      service.emit(_conversations(60, 30), _ConversationCursor());
      service.next = MessagingResult<ConversationPage>.success(
        ConversationPage(
          conversations: _conversations(30, 30),
          nextCursor: _ConversationCursor(),
        ),
      );
      await controller.loadMore();
      expect(controller.state.items.length, 60);
      final moved = _conversation(10, activityRank: 61);
      final newCursor = _ConversationCursor();
      service.emit([moved, ..._conversations(60, 29)], newCursor);
      expect(controller.state.items.length, 30);
      expect(controller.state.items.first, moved);
      expect(controller.state.hasHistoryGap, isTrue);
      final older = _ranks(
        31,
        31,
      ).where((rank) => rank != 10).map((rank) => _conversation(rank)).toList();
      service.next = MessagingResult<ConversationPage>.success(
        ConversationPage(
          conversations: older,
          nextCursor: _ConversationCursor(),
        ),
      );
      await controller.loadMore();
      expect(service.requestedCursor, same(newCursor));
      expect(controller.state.items.length, 60);
      expect(controller.state.items.map((item) => item.id).toSet().length, 60);
      expect(
        controller.state.items.where((item) => item.id == moved.id).single,
        moved,
      );
      expect(controller.state.hasHistoryGap, isFalse);
    });

    test(
      'MCT-62: Invalidates the active account on a session failure',
      () async {
        service.emit(_conversations(60, 30), _ConversationCursor());
        service.live.add(
          MessagingResult<ConversationPage>.failure('session-changed'),
        );
        expect(controller.activeUid, isNull);
        expect(controller.state.items, isEmpty);
        expect(controller.state.isFailed, isTrue);
        final result = await controller.getOrCreateConversation(
          sentryId: _peerId,
        );
        expect(result.errorCode, 'unauthenticated');
      },
    );
  });
}
