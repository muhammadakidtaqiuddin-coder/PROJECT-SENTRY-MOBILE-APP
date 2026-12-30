import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';
import 'package:project_sentry_mobile_app/models/user_profile.dart';
import 'package:project_sentry_mobile_app/services/conversation_initializer.dart';
import 'package:project_sentry_mobile_app/services/conversation_reader.dart';
import 'package:project_sentry_mobile_app/services/conversation_service.dart';
import 'package:project_sentry_mobile_app/services/firebase_conversation_service.dart';

// ==========================================
// TEST FIXTURES
// ==========================================

const ownerUid = 'test-owner';

const peerUid = 'test-peer';

const ownerSentryId = 'SNT-ABCD-EFGH-JKLM';

const peerSentryId = 'SNT-NPQR-STUV-WXYZ';

const conversationId = '${ownerSentryId}_$peerSentryId';

final timestamp = DateTime.utc(2026, 12, 30, 6);

Conversation buildConversation({String creator = ownerUid}) {
  return Conversation(
    id: conversationId,
    participantUids: const [ownerUid, peerUid],
    participantSentryIds: const [ownerSentryId, peerSentryId],
    createdBy: creator,
    createdAt: timestamp,
    updatedAt: timestamp,
    lastMessageId: null,
  );
}

// ==========================================
// COMBINED PERSISTENCE TEST GATEWAY
// ==========================================

/// Deterministic gateway implementing both initialization
/// and retrieval persistence contracts.
///
/// Completers allow tests to control outstanding operations
/// without depending on arbitrary timing delays.
///
/// This is not a simulation of Firestore security rules.
final class _TestGateway
    implements ConversationInitializationGateway, ConversationReadGateway {
  Conversation? existing;

  Contact? contact = Contact(
    contactUid: peerUid,
    sentryId: peerSentryId,
    addedAt: timestamp,
  );

  final profile = UserProfile(
    uid: ownerUid,
    displayName: 'Test Owner',
    sentryId: ownerSentryId,
    createdAt: timestamp,
    updatedAt: timestamp,
  );

  final directories = <String, DirectoryUser>{
    ownerSentryId: DirectoryUser(
      sentryId: ownerSentryId,
      uid: ownerUid,
      displayName: 'Test Owner',
      createdAt: timestamp,
    ),
    peerSentryId: DirectoryUser(
      sentryId: peerSentryId,
      uid: peerUid,
      displayName: 'Test Peer',
      createdAt: timestamp,
    ),
  };

  final updates = StreamController<ConversationReadBatch>.broadcast(sync: true);

  // ------------------------------------------
  // CONTROLLABLE ASYNCHRONOUS OPERATIONS
  // ------------------------------------------

  Completer<void>? profileGate;

  Completer<void>? readGate;

  Completer<void>? writeGate;

  final profileStarted = Completer<void>();

  final readStarted = Completer<void>();

  final writeStarted = Completer<void>();

  // ------------------------------------------
  // OPERATION TRACKING
  // ------------------------------------------

  int profileReads = 0;

  int contactReads = 0;

  int findCalls = 0;

  int createCalls = 0;

  int directReads = 0;

  int pageReads = 0;

  int watchCalls = 0;

  String? lastQueryUid;

  String? readError;

  ConversationReadBatch get currentBatch {
    final conversation = existing;

    return (conversations: [?conversation], nextAnchor: null);
  }

  // ==========================================
  // INITIALIZATION OPERATIONS
  // ==========================================

  @override
  Future<UserProfile?> readOwnProfile(String uid) async {
    profileReads++;

    if (!profileStarted.isCompleted) {
      profileStarted.complete();
    }

    final gate = profileGate;

    if (gate != null) {
      await gate.future;
    }

    return profile;
  }

  @override
  Future<DirectoryUser?> readDirectory(String sentryId) async {
    return directories[sentryId];
  }

  @override
  Future<Contact?> readContact(String ownerUid, String contactUid) async {
    contactReads++;

    return contact;
  }

  @override
  Future<Conversation?> findConversation({
    required String uid,
    required String conversationId,
  }) async {
    findCalls++;

    lastQueryUid = uid;

    return existing;
  }

  @override
  Future<void> createConversation({
    required DirectConversationPair pair,
    required String creatorUid,
  }) async {
    createCalls++;

    existing = Conversation(
      id: pair.id,
      participantUids: pair.participantUids,
      participantSentryIds: pair.participantSentryIds,
      createdBy: creatorUid,
      createdAt: timestamp,
      updatedAt: timestamp,
      lastMessageId: null,
    );

    if (!writeStarted.isCompleted) {
      writeStarted.complete();
    }

    final gate = writeGate;

    if (gate != null) {
      await gate.future;
    }
  }

  // ==========================================
  // RETRIEVAL OPERATIONS
  // ==========================================

  @override
  Future<Conversation?> readConversation({
    required String conversationId,
  }) async {
    directReads++;

    if (!readStarted.isCompleted) {
      readStarted.complete();
    }

    final gate = readGate;

    if (gate != null) {
      await gate.future;
    }

    final error = readError;

    if (error != null) {
      throw ConversationOperationException(error);
    }

    return existing;
  }

  @override
  Future<ConversationReadBatch> readPage({
    required String uid,
    Object? after,
  }) async {
    pageReads++;

    lastQueryUid = uid;

    final error = readError;

    if (error != null) {
      throw ConversationOperationException(error);
    }

    return currentBatch;
  }

  @override
  Stream<ConversationReadBatch> watchPages({required String uid}) {
    watchCalls++;

    lastQueryUid = uid;

    return updates.stream;
  }
}

// ==========================================
// TEST SUITE
// ==========================================

void main() {
  late _TestGateway gateway;

  late FirebaseConversationService service;

  late StreamController<String?> authChanges;

  String? currentUid;

  void changeAccount(String? uid) {
    currentUid = uid;

    authChanges.add(uid);
  }

  setUp(() {
    currentUid = ownerUid;

    gateway = _TestGateway();

    // Deliberately use a single-subscription source.
    // The composed service must share it internally.
    authChanges = StreamController<String?>(sync: true);

    service = FirebaseConversationService.withGateways(
      initializationGateway: gateway,
      readGateway: gateway,
      currentUid: () => currentUid,
      authChanges: authChanges.stream,
    );
  });

  tearDown(() async {
    // Release any test-controlled outstanding operations.
    final gates = [gateway.profileGate, gateway.readGate, gateway.writeGate];

    for (final gate in gates) {
      if (gate != null && !gate.isCompleted) {
        gate.complete();
      }
    }

    await service.close();

    await gateway.updates.close();

    await authChanges.close();
  });

  // ==========================================
  // SERVICE COMPOSITION
  // ==========================================

  group('FirebaseConversationService - Composition', () {
    test('CSV-51: Exposes all four operations through one service', () async {
      final ConversationService contract = service;

      final initialized = await contract.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(initialized.isSuccess, isTrue);

      expect(initialized.data!.id, conversationId);

      expect(gateway.createCalls, 1);

      final retrieved = await contract.getConversation(
        conversationId: conversationId,
      );

      expect(retrieved.isSuccess, isTrue);

      expect(retrieved.data, initialized.data);

      final listed = await contract.listConversations();

      expect(listed.isSuccess, isTrue);

      expect(listed.data!.conversations, [initialized.data]);

      final observation = contract.watchConversations().first;

      gateway.updates.add(gateway.currentBatch);

      final observed = await observation;

      expect(observed.isSuccess, isTrue);

      expect(observed.data!.conversations, [initialized.data]);

      expect(gateway.lastQueryUid, ownerUid);

      expect(gateway.directReads, 1);

      expect(gateway.pageReads, 1);

      expect(gateway.watchCalls, 1);
    });

    test('CSV-52: Rejects all unauthenticated service operations', () async {
      changeAccount(null);

      final initialized = await service.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      final retrieved = await service.getConversation(
        conversationId: conversationId,
      );

      final listed = await service.listConversations();

      final observed = await service.watchConversations().first;

      expect(initialized.errorCode, 'unauthenticated');

      expect(retrieved.errorCode, 'unauthenticated');

      expect(listed.errorCode, 'unauthenticated');

      expect(observed.errorCode, 'unauthenticated');

      expect(gateway.profileReads, 0);

      expect(gateway.createCalls, 0);

      expect(gateway.directReads, 0);

      expect(gateway.pageReads, 0);

      expect(gateway.watchCalls, 0);
    });

    test(
      'CSV-53: Preserves existing conversation reuse and typed failures',
      () async {
        gateway.existing = buildConversation(creator: peerUid);

        gateway.contact = null;

        final reused = await service.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        expect(reused.isSuccess, isTrue);

        expect(reused.data!.createdBy, peerUid);

        expect(gateway.contactReads, 0);

        expect(gateway.createCalls, 0);

        gateway.readError = 'permission-denied';

        final denied = await service.getConversation(
          conversationId: conversationId,
        );

        expect(denied.isFailure, isTrue);

        expect(denied.errorCode, 'permission-denied');

        expect(denied.data, isNull);

        gateway.readError = 'unavailable';

        final unavailable = await service.listConversations();

        expect(unavailable.isFailure, isTrue);

        expect(unavailable.errorCode, 'unavailable');

        expect(unavailable.data, isNull);
      },
    );
  });

  // ==========================================
  // OUTSTANDING OPERATION ISOLATION
  // ==========================================

  group('FirebaseConversationService - Session isolation', () {
    test(
      'CSV-54: Suppresses outstanding reads after an account change',
      () async {
        gateway.existing = buildConversation();

        gateway.readGate = Completer<void>();

        final pending = service.getConversation(conversationId: conversationId);

        await gateway.readStarted.future;

        changeAccount('different-account');

        gateway.readGate!.complete();

        final result = await pending;

        expect(result.errorCode, 'session-changed');

        expect(result.data, isNull);
      },
    );

    test(
      'CSV-55: Invalidates initialization after same-account reauthentication',
      () async {
        gateway.profileGate = Completer<void>();

        final pending = service.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        await gateway.profileStarted.future;

        changeAccount(null);

        changeAccount(ownerUid);

        gateway.profileGate!.complete();

        final result = await pending;

        expect(result.errorCode, 'session-changed');

        expect(result.data, isNull);

        expect(gateway.createCalls, 0);

        // A fresh operation belongs to the new session.
        gateway.profileGate = null;

        final fresh = await service.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        expect(fresh.isSuccess, isTrue);

        expect(gateway.createCalls, 1);
      },
    );

    test(
      'CSV-56: Suppresses mutation results after session invalidation',
      () async {
        gateway.writeGate = Completer<void>();

        final pending = service.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        await gateway.writeStarted.future;

        changeAccount(null);

        changeAccount(ownerUid);

        gateway.writeGate!.complete();

        final result = await pending;

        expect(result.errorCode, 'session-changed');

        expect(result.data, isNull);

        expect(gateway.createCalls, 1);

        // The simulated backend mutation still exists.
        expect(gateway.existing, isNotNull);

        // A new session can recover the established record.
        final recovered = await service.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        expect(recovered.isSuccess, isTrue);

        expect(recovered.data, gateway.existing);

        expect(gateway.createCalls, 1);
      },
    );
  });

  // ==========================================
  // AUTHENTICATION SOURCE RELIABILITY
  // ==========================================

  group('FirebaseConversationService - Authentication reliability', () {
    test(
      'CSV-57: Fails closed when authentication observation fails',
      () async {
        final observation = service.watchConversations().toList();

        expect(gateway.updates.hasListener, isTrue);

        authChanges.addError(StateError('Synthetic authentication error'));

        final results = await observation;

        expect(results.length, 1);

        expect(results.single.errorCode, 'session-changed');

        expect(results.single.data, isNull);

        expect(gateway.updates.hasListener, isFalse);

        final initialized = await service.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        final retrieved = await service.getConversation(
          conversationId: conversationId,
        );

        final listed = await service.listConversations();

        final observed = await service.watchConversations().first;

        expect(initialized.errorCode, 'session-changed');

        expect(retrieved.errorCode, 'session-changed');

        expect(listed.errorCode, 'session-changed');

        expect(observed.errorCode, 'session-changed');

        expect(gateway.createCalls, 0);

        expect(gateway.directReads, 0);

        expect(gateway.pageReads, 0);
      },
    );

    test(
      'CSV-58: Invalidates the service when authentication observation ends',
      () async {
        final observation = service.watchConversations().toList();

        await authChanges.close();

        final results = await observation;

        expect(results.length, 1);

        expect(results.single.errorCode, 'session-changed');

        expect(results.single.data, isNull);

        final result = await service.listConversations();

        expect(result.errorCode, 'session-changed');

        expect(result.data, isNull);

        expect(gateway.pageReads, 0);
      },
    );
  });

  // ==========================================
  // SERVICE DISPOSAL AND SUBSCRIPTIONS
  // ==========================================

  group('FirebaseConversationService - Lifecycle', () {
    test(
      'CSV-59: Closes observations and invalidates pending operations',
      () async {
        gateway.profileGate = Completer<void>();

        final pending = service.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        await gateway.profileStarted.future;

        final observation = service.watchConversations().toList();

        expect(gateway.updates.hasListener, isTrue);

        final firstClose = service.close();

        final secondClose = service.close();

        expect(secondClose, same(firstClose));

        await firstClose;

        expect(service.isClosed, isTrue);

        gateway.profileGate!.complete();

        final pendingResult = await pending;

        expect(pendingResult.errorCode, 'session-changed');

        expect(pendingResult.data, isNull);

        expect(gateway.createCalls, 0);

        final results = await observation;

        expect(results.length, 1);

        expect(results.single.errorCode, 'session-changed');

        expect(gateway.updates.hasListener, isFalse);

        final initialized = await service.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        final retrieved = await service.getConversation(
          conversationId: conversationId,
        );

        final listed = await service.listConversations();

        final observed = await service.watchConversations().first;

        expect(initialized.errorCode, 'session-changed');

        expect(retrieved.errorCode, 'session-changed');

        expect(listed.errorCode, 'session-changed');

        expect(observed.errorCode, 'session-changed');
      },
    );

    test('CSV-60: Manages independent observation subscriptions', () async {
      final first = service.watchConversations().listen((_) {});

      final second = StreamIterator(service.watchConversations());

      try {
        final initial = second.moveNext();

        expect(gateway.watchCalls, 2);

        expect(gateway.updates.hasListener, isTrue);

        await first.cancel();

        // Cancelling one observer must not cancel
        // the other independent observer.
        expect(gateway.updates.hasListener, isTrue);

        gateway.updates.add(gateway.currentBatch);

        expect(await initial, isTrue);

        expect(second.current.isSuccess, isTrue);

        expect(second.current.data!.isEmpty, isTrue);

        final terminal = second.moveNext();

        changeAccount(null);

        expect(await terminal, isTrue);

        expect(second.current.errorCode, 'session-changed');

        expect(second.current.data, isNull);

        expect(await second.moveNext(), isFalse);

        expect(gateway.updates.hasListener, isFalse);
      } finally {
        await first.cancel();

        await second.cancel();
      }
    });
  });
}
