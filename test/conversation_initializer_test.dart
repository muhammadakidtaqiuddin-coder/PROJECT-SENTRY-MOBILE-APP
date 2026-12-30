import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';
import 'package:project_sentry_mobile_app/models/user_profile.dart';
import 'package:project_sentry_mobile_app/services/conversation_initializer.dart';

const ownerUid = 'test-owner';
const peerUid = 'test-peer';

const ownerSentryId = 'SNT-NPQR-STUV-WXYZ';
const peerSentryId = 'SNT-ABCD-EFGH-JKLM';

const expectedConversationId = '${peerSentryId}_$ownerSentryId';

final timestamp = DateTime.utc(2026, 12, 30, 6);

Conversation buildConversation({
  String creator = ownerUid,
  List<String> uids = const [peerUid, ownerUid],
}) {
  return Conversation(
    id: expectedConversationId,
    participantUids: uids,
    participantSentryIds: const [peerSentryId, ownerSentryId],
    createdBy: creator,
    createdAt: timestamp,
    updatedAt: timestamp,
    lastMessageId: null,
  );
}

/// Deterministic gateway for workflow testing.
///
/// This does not simulate Firestore security rules.
final class _TestGateway implements ConversationInitializationGateway {
  UserProfile? profile = UserProfile(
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

  Contact? contact = Contact(
    contactUid: peerUid,
    sentryId: peerSentryId,
    addedAt: timestamp,
  );

  Conversation? existing;

  String? createError;

  bool concurrentCreation = false;

  bool confirmationUnavailable = false;

  void Function()? onFind;

  void Function()? afterCreate;

  int profileReads = 0;
  int contactReads = 0;
  int findCalls = 0;
  int createCalls = 0;

  String? queriedUid;
  String? queriedConversationId;

  DirectConversationPair? writtenPair;

  String? writtenCreator;

  @override
  Future<UserProfile?> readOwnProfile(String uid) async {
    profileReads++;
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
    queriedUid = uid;
    queriedConversationId = conversationId;

    onFind?.call();

    if (confirmationUnavailable && createCalls > 0) {
      throw const ConversationOperationException('unavailable');
    }

    return existing;
  }

  @override
  Future<void> createConversation({
    required DirectConversationPair pair,
    required String creatorUid,
  }) async {
    createCalls++;

    writtenPair = pair;
    writtenCreator = creatorUid;

    final error = createError;

    if (error != null) {
      if (concurrentCreation) {
        existing = buildConversation(creator: peerUid);
      }

      throw ConversationOperationException(error);
    }

    existing = Conversation(
      id: pair.id,
      participantUids: pair.participantUids,
      participantSentryIds: pair.participantSentryIds,
      createdBy: creatorUid,
      createdAt: timestamp,
      updatedAt: timestamp,
      lastMessageId: null,
    );

    afterCreate?.call();
  }
}

void main() {
  late _TestGateway gateway;
  late ConversationInitializer initializer;
  late StreamController<String?> authChanges;

  String? currentUid;

  setUp(() {
    currentUid = ownerUid;

    gateway = _TestGateway();

    authChanges = StreamController<String?>.broadcast();

    initializer = ConversationInitializer(
      gateway: gateway,
      currentUid: () => currentUid,
      authChanges: () => authChanges.stream,
    );
  });

  tearDown(() async {
    await authChanges.close();
  });

  group('ConversationInitializer - Identity validation', () {
    test('CSV-11: Rejects unauthenticated initialization', () async {
      currentUid = null;

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'unauthenticated');
      expect(result.data, isNull);
      expect(gateway.profileReads, 0);
      expect(gateway.createCalls, 0);
    });

    test('CSV-12: Rejects invalid discovery identifiers', () async {
      for (final invalid in ['', ' ', 'invalid-id']) {
        final result = await initializer.getOrCreateDirectConversation(
          sentryId: invalid,
        );

        expect(result.errorCode, 'invalid-sentry-id');
      }

      expect(gateway.profileReads, 0);
      expect(gateway.createCalls, 0);
    });

    test('CSV-13: Requires a registered current identity', () async {
      gateway.profile = null;

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'identity-not-registered');
      expect(gateway.createCalls, 0);
    });

    test('CSV-14: Rejects normalized self-conversations', () async {
      final result = await initializer.getOrCreateDirectConversation(
        sentryId: ' ${ownerSentryId.toLowerCase()} ',
      );

      expect(result.errorCode, 'self-conversation');
      expect(gateway.findCalls, 0);
      expect(gateway.createCalls, 0);
    });

    test('CSV-15: Rejects unavailable target identities', () async {
      gateway.directories.remove(peerSentryId);

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'user-not-found');
      expect(gateway.createCalls, 0);
    });
  });

  group('ConversationInitializer - Creation and reuse', () {
    test('CSV-16: Reuses an existing conversation without a contact', () async {
      gateway.existing = buildConversation(creator: peerUid);

      gateway.contact = null;

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.isSuccess, isTrue);
      expect(result.data, gateway.existing);
      expect(result.data!.createdBy, peerUid);
      expect(gateway.contactReads, 0);
      expect(gateway.createCalls, 0);
    });

    test('CSV-17: Creates a canonical aligned participant pair', () async {
      final result = await initializer.getOrCreateDirectConversation(
        sentryId: ' ${peerSentryId.toLowerCase()} ',
      );

      expect(result.isSuccess, isTrue);
      expect(result.data!.id, expectedConversationId);
      expect(result.data!.createdBy, ownerUid);
      expect(result.data!.lastMessageId, isNull);

      expect(result.data!.participantUids, [peerUid, ownerUid]);

      expect(result.data!.participantSentryIds, [peerSentryId, ownerSentryId]);

      expect(gateway.writtenPair!.id, expectedConversationId);

      expect(gateway.writtenCreator, ownerUid);
      expect(gateway.queriedUid, ownerUid);

      expect(gateway.queriedConversationId, expectedConversationId);

      expect(gateway.createCalls, 1);
      expect(gateway.findCalls, 2);
    });

    test('CSV-18: Requires a saved contact for new creation', () async {
      gateway.contact = null;

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'contact-required');
      expect(gateway.contactReads, 1);
      expect(gateway.createCalls, 0);
    });

    test('CSV-19: Rejects a mismatched contact identity', () async {
      gateway.contact = Contact(
        contactUid: 'different-user',
        sentryId: peerSentryId,
        addedAt: timestamp,
      );

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'identity-mismatch');
      expect(gateway.createCalls, 0);
    });

    test('CSV-20: Rejects an inconsistent owner directory', () async {
      gateway.directories[ownerSentryId] = DirectoryUser(
        sentryId: ownerSentryId,
        uid: 'different-user',
        displayName: 'Test User',
        createdAt: timestamp,
      );

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'identity-mismatch');
      expect(gateway.createCalls, 0);
    });
  });

  group('ConversationInitializer - Reconciliation', () {
    test('CSV-21: Reconciles simulated concurrent creation', () async {
      gateway.createError = 'permission-denied';
      gateway.concurrentCreation = true;

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.isSuccess, isTrue);
      expect(result.data!.createdBy, peerUid);
      expect(gateway.createCalls, 1);
      expect(gateway.findCalls, 2);
    });

    test('CSV-22: Preserves definitive permission denial', () async {
      gateway.createError = 'permission-denied';

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'permission-denied');
      expect(result.data, isNull);
      expect(gateway.createCalls, 1);
    });

    test('CSV-23: Does not replay an uncertain creation', () async {
      gateway.createError = 'deadline-exceeded';

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'unknown-commit-outcome');
      expect(result.data, isNull);
      expect(gateway.createCalls, 1);
      expect(gateway.findCalls, 2);
    });

    test('CSV-24: Retries only acknowledged post-commit reads', () async {
      gateway.confirmationUnavailable = true;

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'committed-refresh-required');

      expect(gateway.createCalls, 1);

      // Initial lookup plus three confirmation attempts.
      expect(gateway.findCalls, 4);

      expect(gateway.existing, isNotNull);
      expect(result.data, isNull);
    });
  });

  group('ConversationInitializer - Session and identity isolation', () {
    test('CSV-25: Rejects a session change before creation', () async {
      gateway.onFind = () {
        currentUid = 'different-account';
        authChanges.add(currentUid);
      };

      final result = await initializer.getOrCreateDirectConversation(
        sentryId: peerSentryId,
      );

      expect(result.errorCode, 'session-changed');
      expect(result.data, isNull);
      expect(gateway.createCalls, 0);
    });

    test(
      'CSV-26: Rejects an inconsistent existing participant mapping',
      () async {
        gateway.existing = buildConversation(uids: const [ownerUid, peerUid]);

        final result = await initializer.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        expect(result.errorCode, 'identity-mismatch');
        expect(result.data, isNull);
        expect(gateway.createCalls, 0);
      },
    );

    test(
      'CSV-27: Suppresses results after a post-write session change',
      () async {
        gateway.afterCreate = () {
          currentUid = null;
          authChanges.add(null);
        };

        final result = await initializer.getOrCreateDirectConversation(
          sentryId: peerSentryId,
        );

        expect(result.errorCode, 'session-changed');
        expect(result.data, isNull);

        // Changing sessions cannot undo an acknowledged backend write.
        expect(gateway.createCalls, 1);
        expect(gateway.existing, isNotNull);
      },
    );
  });
}
