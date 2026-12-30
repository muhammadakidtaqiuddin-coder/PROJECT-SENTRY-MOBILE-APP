import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/services/conversation_initializer.dart';
import 'package:project_sentry_mobile_app/services/conversation_reader.dart';
import 'package:project_sentry_mobile_app/services/conversation_service.dart';

// ==========================================
// TEST FIXTURES
// ==========================================

const ownerUid = 'test-owner';

const ownerSentryId = 'SNT-ABCD-EFGH-JKLM';

final timestamp = DateTime.utc(2026, 12, 30, 6);

/// Creates a structurally valid conversation for testing.
Conversation createConversation(
  int index, {
  String memberUid = ownerUid,
  DateTime? instant,
}) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  final peerSentryId = 'SNT-NPQR-STUV-WXY${alphabet[index]}';

  final peerUid = 'test-peer-$index';

  final time = instant ?? timestamp;

  return Conversation(
    id: Conversation.canonicalId(ownerSentryId, peerSentryId),
    participantUids: [memberUid, peerUid],
    participantSentryIds: [ownerSentryId, peerSentryId],
    createdBy: memberUid,
    createdAt: time,
    updatedAt: time,
    lastMessageId: null,
  );
}

/// Generates a deterministic conversation page with
/// descending document identifier ordering.
List<Conversation> createOrderedPage(int count) {
  final conversations = List.generate(
    count,
    (index) => createConversation(index),
  );

  conversations.sort((first, second) => second.id.compareTo(first.id));

  return conversations;
}

// ==========================================
// FOREIGN PAGINATION CURSOR
// ==========================================

final class _ForeignCursor implements ConversationCursor {
  const _ForeignCursor();
}

// ==========================================
// INJECTABLE TEST GATEWAY
// ==========================================

/// Deterministic persistence double supporting direct reads,
/// pagination and real-time observation.
///
/// This gateway does not simulate Firestore security rules,
/// native snapshot metadata or deployed index behaviour.
final class _TestReadGateway implements ConversationReadGateway {
  // ------------------------------------------
  // CONFIGURABLE RESPONSES
  // ------------------------------------------

  Conversation? conversation = createConversation(0);

  ConversationReadBatch batch = (
    conversations: <Conversation>[],
    nextAnchor: null,
  );

  String? errorCode;

  // ------------------------------------------
  // REQUEST TRACKING
  // ------------------------------------------

  String? requestedId;

  String? requestedUid;

  Object? requestedAnchor;

  String? watchedUid;

  void Function()? onRead;

  int directReads = 0;

  int pageReads = 0;

  int watchCalls = 0;

  // ------------------------------------------
  // REAL-TIME OBSERVATION SOURCE
  // ------------------------------------------

  final updates = StreamController<ConversationReadBatch>.broadcast(sync: true);

  // ------------------------------------------
  // DIRECT DOCUMENT RETRIEVAL
  // ------------------------------------------

  @override
  Future<Conversation?> readConversation({
    required String conversationId,
  }) async {
    directReads++;

    requestedId = conversationId;

    onRead?.call();

    final error = errorCode;

    if (error != null) {
      throw ConversationOperationException(error);
    }

    return conversation;
  }

  // ------------------------------------------
  // PAGINATED CONVERSATION RETRIEVAL
  // ------------------------------------------

  @override
  Future<ConversationReadBatch> readPage({
    required String uid,
    Object? after,
  }) async {
    pageReads++;

    requestedUid = uid;

    requestedAnchor = after;

    onRead?.call();

    final error = errorCode;

    if (error != null) {
      throw ConversationOperationException(error);
    }

    return batch;
  }

  // ------------------------------------------
  // REAL-TIME CONVERSATION OBSERVATION
  // ------------------------------------------

  @override
  Stream<ConversationReadBatch> watchPages({required String uid}) {
    watchCalls++;

    watchedUid = uid;

    return updates.stream;
  }
}

// ==========================================
// TEST SUITE
// ==========================================

void main() {
  late _TestReadGateway gateway;

  late ConversationReader reader;

  late StreamController<String?> authChanges;

  String? currentUid;

  // ------------------------------------------
  // AUTHENTICATION SIMULATION
  // ------------------------------------------

  void changeAccount(String? uid) {
    currentUid = uid;

    authChanges.add(uid);
  }

  // ------------------------------------------
  // TEST INITIALIZATION
  // ------------------------------------------

  setUp(() {
    currentUid = ownerUid;

    gateway = _TestReadGateway();

    authChanges = StreamController<String?>.broadcast(sync: true);

    reader = ConversationReader(
      gateway: gateway,
      currentUid: () => currentUid,
      authChanges: authChanges.stream,
    );
  });

  // ------------------------------------------
  // TEST RESOURCE CLEANUP
  // ------------------------------------------

  tearDown(() async {
    await reader.close();

    await gateway.updates.close();

    await authChanges.close();
  });

  // ==========================================
  // DIRECT CONVERSATION RETRIEVAL
  // CSV-28 THROUGH CSV-33
  // ==========================================

  group('ConversationReader - Direct retrieval', () {
    test('CSV-28: Rejects unauthenticated retrieval operations', () async {
      changeAccount(null);

      final direct = await reader.getConversation(
        conversationId: createConversation(0).id,
      );

      final page = await reader.listConversations();

      expect(direct.errorCode, 'unauthenticated');
      expect(page.errorCode, 'unauthenticated');

      expect(direct.data, isNull);
      expect(page.data, isNull);

      expect(gateway.directReads, 0);
      expect(gateway.pageReads, 0);
    });

    test('CSV-29: Rejects invalid canonical document identifiers', () async {
      for (final invalid in [
        '',
        ' ',
        'invalid-conversation',
        '${createConversation(0).id}/extra',
        createConversation(0).id.toLowerCase(),
      ]) {
        final result = await reader.getConversation(conversationId: invalid);

        expect(result.errorCode, 'invalid-conversation-id');

        expect(result.data, isNull);
      }

      expect(gateway.directReads, 0);
    });

    test('CSV-30: Retrieves the requested authorized conversation', () async {
      final expected = gateway.conversation!;

      final result = await reader.getConversation(conversationId: expected.id);

      expect(result.isSuccess, isTrue);
      expect(result.data, expected);
      expect(gateway.requestedId, expected.id);
      expect(gateway.directReads, 1);
    });

    test('CSV-31: Distinguishes absence from permission denial', () async {
      final id = createConversation(0).id;

      gateway.conversation = null;

      final absent = await reader.getConversation(conversationId: id);

      expect(absent.errorCode, 'not-found');

      gateway.errorCode = 'permission-denied';

      final denied = await reader.getConversation(conversationId: id);

      expect(denied.errorCode, 'permission-denied');

      expect(denied.data, isNull);
    });

    test('CSV-32: Rejects unexpected document identity', () async {
      gateway.conversation = createConversation(1);

      final result = await reader.getConversation(
        conversationId: createConversation(0).id,
      );

      expect(result.errorCode, 'invalid-conversation-data');

      expect(result.data, isNull);
    });

    test('CSV-33: Rejects records outside current membership', () async {
      final unrelated = createConversation(0, memberUid: 'different-account');

      gateway.conversation = unrelated;

      gateway.batch = (conversations: [unrelated], nextAnchor: null);

      final direct = await reader.getConversation(conversationId: unrelated.id);

      final page = await reader.listConversations();

      expect(direct.errorCode, 'permission-denied');

      expect(page.errorCode, 'permission-denied');

      expect(direct.data, isNull);
      expect(page.data, isNull);
    });
  });

  // ==========================================
  // CONVERSATION PAGINATION
  // CSV-34 THROUGH CSV-39
  // ==========================================

  group('ConversationReader - Pagination', () {
    test('CSV-34: Returns a confirmed empty conversation page', () async {
      final result = await reader.listConversations();

      expect(result.isSuccess, isTrue);

      expect(result.data!.isEmpty, isTrue);

      expect(result.data!.mayHaveMore, isFalse);

      expect(result.data!.nextCursor, isNull);

      expect(gateway.requestedUid, ownerUid);

      expect(gateway.requestedAnchor, isNull);
    });

    test('CSV-35: Preserves timestamp and identifier ordering', () async {
      final newest = createConversation(
        0,
        instant: timestamp.add(const Duration(seconds: 1)),
      );

      final second = createConversation(2);

      final third = createConversation(1);

      final ordered = [newest, second, third];

      gateway.batch = (conversations: ordered, nextAnchor: null);

      final result = await reader.listConversations();

      expect(result.isSuccess, isTrue);

      expect(result.data!.conversations, orderedEquals(ordered));

      expect(result.data!.mayHaveMore, isFalse);

      ordered.clear();

      expect(result.data!.conversations.length, 3);
    });

    test('CSV-36: Forwards an issued cursor to the next page', () async {
      final anchor = Object();

      gateway.batch = (
        conversations: createOrderedPage(30),
        nextAnchor: anchor,
      );

      final first = await reader.listConversations();

      expect(first.isSuccess, isTrue);

      expect(first.data!.conversations.length, 30);

      expect(first.data!.mayHaveMore, isTrue);

      final cursor = first.data!.nextCursor;

      gateway.batch = (conversations: <Conversation>[], nextAnchor: null);

      final next = await reader.listConversations(after: cursor);

      expect(next.isSuccess, isTrue);

      expect(next.data!.isEmpty, isTrue);

      expect(next.data!.nextCursor, isNull);

      expect(gateway.requestedAnchor, same(anchor));

      expect(gateway.pageReads, 2);
    });

    test('CSV-37: Rejects foreign service and fabricated cursors', () async {
      gateway.batch = (
        conversations: createOrderedPage(30),
        nextAnchor: Object(),
      );

      final first = await reader.listConversations();

      final otherGateway = _TestReadGateway();

      final otherReader = ConversationReader(
        gateway: otherGateway,
        currentUid: () => currentUid,
        authChanges: authChanges.stream,
      );

      try {
        final foreign = await otherReader.listConversations(
          after: first.data!.nextCursor,
        );

        final fabricated = await reader.listConversations(
          after: const _ForeignCursor(),
        );

        expect(foreign.errorCode, 'invalid-cursor');

        expect(fabricated.errorCode, 'invalid-cursor');

        expect(otherGateway.pageReads, 0);

        expect(gateway.pageReads, 1);
      } finally {
        await otherReader.close();

        await otherGateway.updates.close();
      }
    });

    test(
      'CSV-38: Rejects cursors after same-account reauthentication',
      () async {
        gateway.batch = (
          conversations: createOrderedPage(30),
          nextAnchor: Object(),
        );

        final initial = await reader.listConversations();

        final cursor = initial.data!.nextCursor;

        changeAccount(null);

        changeAccount(ownerUid);

        final stale = await reader.listConversations(after: cursor);

        expect(stale.errorCode, 'invalid-cursor');

        expect(stale.data, isNull);

        expect(gateway.pageReads, 1);

        final refreshed = await reader.listConversations();

        expect(refreshed.isSuccess, isTrue);

        expect(gateway.pageReads, 2);
      },
    );

    test('CSV-39: Rejects malformed pagination results', () async {
      final conversation = createConversation(0);

      final malformed = <ConversationReadBatch>[
        (conversations: [conversation, conversation], nextAnchor: null),
        (
          conversations: [createConversation(0), createConversation(1)],
          nextAnchor: null,
        ),
        (conversations: createOrderedPage(31), nextAnchor: Object()),
        (conversations: createOrderedPage(30), nextAnchor: null),
        (conversations: [conversation], nextAnchor: Object()),
      ];

      for (final batch in malformed) {
        gateway.batch = batch;

        final result = await reader.listConversations();

        expect(result.errorCode, 'invalid-conversation-data');

        expect(result.data, isNull);
      }
    });
  });

  // ==========================================
  // AUTHENTICATION SESSION RELIABILITY
  // CSV-40 THROUGH CSV-41
  // ==========================================

  group('ConversationReader - Session reliability', () {
    test(
      'CSV-40: Suppresses retrieval results after session changes',
      () async {
        gateway.onRead = () {
          changeAccount('different-account');
        };

        final direct = await reader.getConversation(
          conversationId: createConversation(0).id,
        );

        expect(direct.errorCode, 'session-changed');

        expect(direct.data, isNull);

        changeAccount(ownerUid);

        gateway.batch = (
          conversations: [createConversation(0)],
          nextAnchor: null,
        );

        gateway.onRead = () {
          changeAccount(null);

          changeAccount(ownerUid);
        };

        final page = await reader.listConversations();

        expect(page.errorCode, 'session-changed');

        expect(page.data, isNull);
      },
    );

    test('CSV-41: Rejects operations after auth failure or disposal', () async {
      authChanges.addError(StateError('Synthetic authentication error'));

      final failed = await reader.listConversations();

      expect(failed.errorCode, 'session-changed');

      expect(failed.data, isNull);

      expect(gateway.pageReads, 0);

      await reader.close();

      final disposed = await reader.getConversation(
        conversationId: createConversation(0).id,
      );

      expect(disposed.errorCode, 'session-changed');

      expect(disposed.data, isNull);

      expect(gateway.directReads, 0);
    });
  });

  // ==========================================
  // REAL-TIME CONVERSATION OBSERVATION
  // CSV-42 THROUGH CSV-50
  // ==========================================

  group('ConversationReader - Live observation', () {
    test('CSV-42: Rejects unauthenticated observation', () async {
      changeAccount(null);

      final results = await reader.watchConversations().toList();

      expect(results.length, 1);

      expect(results.single.errorCode, 'unauthenticated');

      expect(results.single.data, isNull);

      expect(gateway.watchCalls, 0);
    });

    test('CSV-43: Emits successive confirmed conversation pages', () async {
      final iterator = StreamIterator(reader.watchConversations());

      try {
        // Initial confirmed empty page.
        final initialEvent = iterator.moveNext();

        gateway.updates.add((
          conversations: <Conversation>[],
          nextAnchor: null,
        ));

        expect(await initialEvent, isTrue);

        expect(iterator.current.isSuccess, isTrue);

        expect(iterator.current.data!.isEmpty, isTrue);

        // Subsequent confirmed conversation update.
        final conversation = createConversation(0);

        final updatedEvent = iterator.moveNext();

        gateway.updates.add((conversations: [conversation], nextAnchor: null));

        expect(await updatedEvent, isTrue);

        expect(iterator.current.isSuccess, isTrue);

        expect(iterator.current.data!.conversations, [conversation]);

        expect(gateway.watchCalls, 1);

        expect(gateway.watchedUid, ownerUid);
      } finally {
        await iterator.cancel();
      }
    });

    test('CSV-44: Supports pagination from a live window cursor', () async {
      final anchor = Object();

      final observation = reader.watchConversations().first;

      gateway.updates.add((
        conversations: createOrderedPage(30),
        nextAnchor: anchor,
      ));

      final first = await observation;

      expect(first.isSuccess, isTrue);

      expect(first.data!.conversations.length, 30);

      expect(first.data!.mayHaveMore, isTrue);

      expect(first.data!.nextCursor, isNotNull);

      gateway.batch = (conversations: <Conversation>[], nextAnchor: null);

      final next = await reader.listConversations(
        after: first.data!.nextCursor,
      );

      expect(next.isSuccess, isTrue);

      expect(next.data!.isEmpty, isTrue);

      expect(gateway.requestedAnchor, same(anchor));
    });

    test('CSV-45: Rejects unauthorized observation records', () async {
      final observation = reader.watchConversations().toList();

      gateway.updates.add((
        conversations: [createConversation(0, memberUid: 'different-account')],
        nextAnchor: null,
      ));

      final results = await observation;

      expect(results.length, 1);

      expect(results.single.errorCode, 'permission-denied');

      expect(results.single.data, isNull);

      expect(gateway.updates.hasListener, isFalse);
    });

    test('CSV-46: Maps observation failures to typed results', () async {
      final observation = reader.watchConversations().toList();

      gateway.updates.addError(
        const ConversationOperationException('unavailable'),
      );

      final results = await observation;

      expect(results.length, 1);

      expect(results.single.isFailure, isTrue);

      expect(results.single.errorCode, 'unavailable');

      expect(results.single.data, isNull);
    });

    test(
      'CSV-47: Invalidates silent listeners on account transitions',
      () async {
        final observation = reader.watchConversations().toList();

        expect(gateway.updates.hasListener, isTrue);

        // No new Firestore event is necessary to invalidate
        // an observation belonging to an earlier session.
        changeAccount(null);

        changeAccount(ownerUid);

        final results = await observation;

        expect(results.length, 1);

        expect(results.single.errorCode, 'session-changed');

        expect(results.single.data, isNull);

        expect(gateway.updates.hasListener, isFalse);
      },
    );

    test('CSV-48: Terminates observation when the reader closes', () async {
      final observation = reader.watchConversations().toList();

      await reader.close();

      final results = await observation;

      expect(results.length, 1);

      expect(results.single.errorCode, 'session-changed');

      expect(results.single.data, isNull);

      expect(gateway.updates.hasListener, isFalse);
    });

    test('CSV-49: Releases the upstream listener on cancellation', () async {
      final subscription = reader.watchConversations().listen((_) {});

      expect(gateway.updates.hasListener, isTrue);

      await subscription.cancel();

      expect(gateway.updates.hasListener, isFalse);

      // A new independent observation remains available.
      final fresh = reader.watchConversations().first;

      gateway.updates.add((conversations: <Conversation>[], nextAnchor: null));

      final result = await fresh;

      expect(result.isSuccess, isTrue);

      expect(gateway.watchCalls, 2);
    });

    test('CSV-50: Suppresses queued successes after session changes', () async {
      final observation = reader.watchConversations().toList();

      gateway.updates.add((
        conversations: [createConversation(0)],
        nextAnchor: null,
      ));

      // Invalidate the session before the queued successful
      // observation can reach the consumer.
      changeAccount('different-account');

      final results = await observation;

      expect(results.length, 1);

      expect(results.single.errorCode, 'session-changed');

      expect(results.single.data, isNull);

      expect(results.any((result) => result.isSuccess), isFalse);
    });
  });
}
