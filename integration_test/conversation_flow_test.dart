import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/services/conversation_service.dart';
import 'package:project_sentry_mobile_app/services/firebase_conversation_service.dart';

import 'support/emulator_fixture.dart';

// ==========================================
// SYNTHETIC ACCOUNT FIXTURES
// ==========================================

typedef _Account = ({String email, String uid, String sentryId});

typedef _AccountPair = ({_Account owner, _Account peer});

const _observationTimeout = Duration(seconds: 30);

// ==========================================
// FIXTURE UTILITIES
// ==========================================

Future<_Account> _registerAccount(EmulatorFixture fixture) async {
  final email = await fixture.account();

  final sentryId = await fixture.register();

  return (email: email, uid: fixture.uid, sentryId: sentryId);
}

Future<_AccountPair> _registerPair(EmulatorFixture fixture) async {
  final peer = await _registerAccount(fixture);

  final owner = await _registerAccount(fixture);

  return (owner: owner, peer: peer);
}

Future<void> _addContact(EmulatorFixture fixture, String sentryId) async {
  final result = await fixture.contacts.addContact(sentryId: sentryId);

  expect(result.isSuccess, isTrue, reason: result.message);
}

// ==========================================
// SERVICE LIFECYCLE UTILITIES
// ==========================================

Future<void> _withService(
  EmulatorFixture fixture,
  Future<void> Function(FirebaseConversationService service) run,
) async {
  final service = FirebaseConversationService(
    auth: fixture.auth,
    firestore: fixture.db,
  );

  try {
    await run(service);
  } finally {
    await service.close();
  }
}

Future<Conversation> _initializeConversation(
  FirebaseConversationService service,
  String sentryId,
) async {
  final result = await service.getOrCreateDirectConversation(
    sentryId: sentryId,
  );

  expect(result.isSuccess, isTrue, reason: result.message);

  expect(result.data, isNotNull);

  return result.data!;
}

// ==========================================
// OBSERVATION UTILITIES
// ==========================================

Future<ConversationPage> _awaitPage(
  StreamIterator<MessagingResult<ConversationPage>> iterator,
  bool Function(ConversationPage page) matches,
) async {
  while (await iterator.moveNext().timeout(_observationTimeout)) {
    final result = iterator.current;

    expect(result.isSuccess, isTrue, reason: result.message);

    final page = result.data!;

    if (matches(page)) {
      return page;
    }
  }

  throw StateError('Observation ended before the expected page arrived.');
}

// ==========================================
// CONFIRMED PERSISTENCE UTILITIES
// ==========================================

Future<Conversation> _readConfirmedConversation(
  EmulatorFixture fixture,
  String conversationId,
) async {
  final snapshot = await fixture.db
      .collection('conversations')
      .doc(conversationId)
      .get(const GetOptions(source: Source.server));

  expect(snapshot.exists, isTrue);

  expect(snapshot.metadata.isFromCache, isFalse);

  expect(snapshot.metadata.hasPendingWrites, isFalse);

  final data = snapshot.data()!;

  expect(data.keys.toSet(), {
    'participantUids',
    'participantSentryIds',
    'createdBy',
    'createdAt',
    'updatedAt',
    'lastMessageId',
  });

  expect(data['createdAt'], isA<Timestamp>());

  expect(data['updatedAt'], isA<Timestamp>());

  return Conversation.fromFirestore(id: snapshot.id, data: data);
}

void _expectOrdered(List<Conversation> conversations) {
  for (var index = 1; index < conversations.length; index++) {
    final previous = conversations[index - 1];

    final current = conversations[index];

    final timeOrder = previous.updatedAt.compareTo(current.updatedAt);

    final validOrder =
        timeOrder > 0 ||
        (timeOrder == 0 && previous.id.compareTo(current.id) > 0);

    expect(
      validOrder,
      isTrue,
      reason: 'Conversation ordering is inconsistent.',
    );
  }
}

// ==========================================
// INTEGRATION TEST ENTRY POINT
// ==========================================

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    const useEmulators = bool.fromEnvironment(
      'SENTRY_USE_EMULATORS',
      defaultValue: false,
    );

    if (!kDebugMode || appFlavor != 'acceptance' || !useEmulators) {
      throw StateError(
        'Conversation integration tests require '
        'the debug acceptance flavour and emulator mode.',
      );
    }

    await EmulatorFixture.initialize();
  });

  // ------------------------------------------
  // ISOLATED SCENARIO EXECUTION
  // ------------------------------------------

  void scenario(
    String name,
    Future<void> Function(EmulatorFixture fixture) run, {
    Duration timeout = const Duration(minutes: 2),
  }) {
    testWidgets(name, (tester) async {
      await tester.runAsync(() async {
        final fixture = EmulatorFixture();

        await fixture.auth.signOut();

        try {
          await run(fixture);
        } finally {
          await fixture.auth.signOut();
        }
      });
    }, timeout: Timeout(timeout));
  }

  // ==========================================
  // CVI-01: UNAUTHENTICATED ACCESS
  // ==========================================

  scenario('CVI-01: Rejects unauthenticated conversation operations', (
    fixture,
  ) async {
    const aliceId = 'SNT-ABCD-EFGH-JKLM';

    const bobId = 'SNT-NPQR-STUV-WXYZ';

    final conversationId = Conversation.canonicalId(aliceId, bobId);

    await _withService(fixture, (service) async {
      final initialized = await service.getOrCreateDirectConversation(
        sentryId: bobId,
      );

      final retrieved = await service.getConversation(
        conversationId: conversationId,
      );

      final listed = await service.listConversations();

      final observed = await service.watchConversations().first.timeout(
        _observationTimeout,
      );

      expect(initialized.errorCode, 'unauthenticated');

      expect(retrieved.errorCode, 'unauthenticated');

      expect(listed.errorCode, 'unauthenticated');

      expect(observed.errorCode, 'unauthenticated');

      expect(initialized.data, isNull);
      expect(retrieved.data, isNull);
      expect(listed.data, isNull);
      expect(observed.data, isNull);
    });
  });

  // ==========================================
  // CVI-02: ELIGIBILITY AND CREATION
  // ==========================================

  scenario('CVI-02: Requires contact eligibility and confirms creation', (
    fixture,
  ) async {
    final pair = await _registerPair(fixture);

    await _withService(fixture, (service) async {
      final missingContact = await service.getOrCreateDirectConversation(
        sentryId: pair.peer.sentryId,
      );

      expect(missingContact.errorCode, 'contact-required');

      expect(missingContact.data, isNull);

      final initialPage = await service.listConversations();

      expect(initialPage.isSuccess, isTrue, reason: initialPage.message);

      expect(initialPage.data!.isEmpty, isTrue);

      await _addContact(fixture, pair.peer.sentryId);

      final conversation = await _initializeConversation(
        service,
        ' ${pair.peer.sentryId.toLowerCase()} ',
      );

      final canonical = Conversation.canonicalPair(
        firstUid: pair.owner.uid,
        firstSentryId: pair.owner.sentryId,
        secondUid: pair.peer.uid,
        secondSentryId: pair.peer.sentryId,
      );

      expect(conversation.id, canonical.id);

      expect(conversation.participantUids, canonical.participantUids);

      expect(conversation.participantSentryIds, canonical.participantSentryIds);

      expect(conversation.createdBy, pair.owner.uid);

      expect(conversation.createdAt, conversation.updatedAt);

      expect(conversation.lastMessageId, isNull);

      final persisted = await _readConfirmedConversation(
        fixture,
        conversation.id,
      );

      expect(persisted, conversation);

      final retrieved = await service.getConversation(
        conversationId: conversation.id,
      );

      expect(retrieved.isSuccess, isTrue, reason: retrieved.message);

      expect(retrieved.data, conversation);

      final repeated = await _initializeConversation(
        service,
        pair.peer.sentryId,
      );

      expect(repeated, conversation);

      final listed = await service.listConversations();

      expect(listed.isSuccess, isTrue, reason: listed.message);

      expect(listed.data!.conversations, [conversation]);
    });
  });

  // ==========================================
  // CVI-03: EXISTING MEMBERSHIP AND REUSE
  // ==========================================

  scenario('CVI-03: Preserves conversation reuse after contact removal', (
    fixture,
  ) async {
    final pair = await _registerPair(fixture);

    await _addContact(fixture, pair.peer.sentryId);

    late Conversation original;

    await _withService(fixture, (service) async {
      original = await _initializeConversation(service, pair.peer.sentryId);

      final removed = await fixture.contacts.removeContact(
        contactUid: pair.peer.uid,
      );

      expect(removed.isSuccess, isTrue, reason: removed.message);

      final remaining = await fixture.contacts.getContacts();

      expect(remaining.isSuccess, isTrue);

      expect(remaining.data, isEmpty);

      final reused = await _initializeConversation(service, pair.peer.sentryId);

      expect(reused, original);
    });

    // Reopen from the opposite participant account.
    await fixture.login(pair.peer.email);

    final reciprocal = await fixture.contacts.getContacts();

    expect(reciprocal.isSuccess, isTrue);

    expect(reciprocal.data, isEmpty);

    await _withService(fixture, (service) async {
      final reversed = await _initializeConversation(
        service,
        pair.owner.sentryId,
      );

      expect(reversed, original);

      expect(reversed.createdBy, pair.owner.uid);

      final retrieved = await service.getConversation(
        conversationId: original.id,
      );

      expect(retrieved.isSuccess, isTrue, reason: retrieved.message);

      expect(retrieved.data, original);

      final listed = await service.listConversations();

      expect(listed.isSuccess, isTrue);

      expect(listed.data!.conversations, [original]);
    });
  });

  // ==========================================
  // CVI-04: UNRELATED ACCOUNT ISOLATION
  // ==========================================

  scenario('CVI-04: Isolates conversations from unrelated accounts', (
    fixture,
  ) async {
    final pair = await _registerPair(fixture);

    await _addContact(fixture, pair.peer.sentryId);

    late Conversation conversation;

    await _withService(fixture, (service) async {
      conversation = await _initializeConversation(service, pair.peer.sentryId);
    });

    final unrelated = await _registerAccount(fixture);

    expect(conversation.containsParticipant(unrelated.uid), isFalse);

    await _withService(fixture, (service) async {
      final denied = await service.getConversation(
        conversationId: conversation.id,
      );

      expect(denied.errorCode, 'permission-denied');

      expect(denied.data, isNull);

      final listed = await service.listConversations();

      expect(listed.isSuccess, isTrue, reason: listed.message);

      expect(listed.data!.isEmpty, isTrue);

      final observed = await service.watchConversations().first.timeout(
        _observationTimeout,
      );

      expect(observed.isSuccess, isTrue, reason: observed.message);

      expect(observed.data!.isEmpty, isTrue);
    });
  });

  // ==========================================
  // CVI-05: CONCURRENT INITIALIZATION
  // ==========================================

  scenario('CVI-05: Concurrent initialization converges on one conversation', (
    fixture,
  ) async {
    final pair = await _registerPair(fixture);

    await _addContact(fixture, pair.peer.sentryId);

    await _withService(fixture, (service) async {
      final canonicalId = Conversation.canonicalId(
        pair.owner.sentryId,
        pair.peer.sentryId,
      );

      final results = await Future.wait([
        service.getOrCreateDirectConversation(sentryId: pair.peer.sentryId),
        service.getOrCreateDirectConversation(sentryId: pair.peer.sentryId),
      ]);

      expect(
        results.any((result) => result.isSuccess),
        isTrue,
        reason: 'Neither initialization was confirmed.',
      );

      final confirmed = await _readConfirmedConversation(fixture, canonicalId);

      for (final result in results) {
        if (result.isSuccess) {
          expect(result.data, confirmed);
        } else {
          // A concurrent request may encounter pending
          // local state or an unresolved write outcome.
          expect(
            result.errorCode,
            isIn([
              'permission-denied',
              'unavailable',
              'unknown-commit-outcome',
              'committed-refresh-required',
            ]),
          );

          expect(result.data, isNull);
        }
      }

      final recovered = await _initializeConversation(
        service,
        pair.peer.sentryId,
      );

      expect(recovered, confirmed);

      final listed = await service.listConversations();

      expect(listed.isSuccess, isTrue, reason: listed.message);

      expect(listed.data!.conversations, [confirmed]);

      expect(confirmed.createdBy, pair.owner.uid);

      expect(confirmed.createdAt, confirmed.updatedAt);
    });
  });

  // ==========================================
  // CVI-06: LIVE CONFIRMED OBSERVATION
  // ==========================================

  scenario('CVI-06: Observes confirmed conversation creation in real time', (
    fixture,
  ) async {
    final pair = await _registerPair(fixture);

    await _addContact(fixture, pair.peer.sentryId);

    await _withService(fixture, (service) async {
      final iterator = StreamIterator(service.watchConversations());

      try {
        final initial = await _awaitPage(iterator, (page) => page.isEmpty);

        expect(initial.isEmpty, isTrue);

        final expectedId = Conversation.canonicalId(
          pair.owner.sentryId,
          pair.peer.sentryId,
        );

        final pendingUpdate = _awaitPage(
          iterator,
          (page) => page.conversations.any(
            (conversation) => conversation.id == expectedId,
          ),
        );

        final initialized = await _initializeConversation(
          service,
          pair.peer.sentryId,
        );

        final updated = await pendingUpdate;

        expect(updated.conversations, [initialized]);

        final persisted = await _readConfirmedConversation(fixture, expectedId);

        expect(updated.conversations.single, persisted);

        expect(updated.conversations.single.createdAt, initialized.createdAt);
      } finally {
        await iterator.cancel();
      }
    });
  });

  // ==========================================
  // CVI-07: AUTHENTICATION LIFECYCLE
  // ==========================================

  scenario('CVI-07: Terminates observations when the account signs out', (
    fixture,
  ) async {
    final pair = await _registerPair(fixture);

    await _addContact(fixture, pair.peer.sentryId);

    await _withService(fixture, (service) async {
      final conversation = await _initializeConversation(
        service,
        pair.peer.sentryId,
      );

      final iterator = StreamIterator(service.watchConversations());

      try {
        final initial = await _awaitPage(
          iterator,
          (page) =>
              page.conversations.any((record) => record.id == conversation.id),
        );

        expect(initial.conversations, [conversation]);

        await fixture.auth.signOut();

        var invalidated = false;

        while (await iterator.moveNext().timeout(_observationTimeout)) {
          final result = iterator.current;

          if (result.isFailure) {
            expect(result.errorCode, 'session-changed');

            expect(result.data, isNull);

            invalidated = true;

            break;
          }

          fail(
            'A successful observation was emitted '
            'after account sign-out.',
          );
        }

        expect(invalidated, isTrue);

        expect(await iterator.moveNext().timeout(_observationTimeout), isFalse);

        final unauthorized = await service.listConversations();

        expect(unauthorized.errorCode, 'unauthenticated');

        await fixture.login(pair.owner.email);

        final refreshed = await service.listConversations();

        expect(refreshed.isSuccess, isTrue, reason: refreshed.message);

        expect(refreshed.data!.conversations, [conversation]);
      } finally {
        await iterator.cancel();
      }
    });
  });

  // ==========================================
  // CVI-08: NATIVE FIRESTORE PAGINATION
  // ==========================================

  scenario('CVI-08: Paginates 31 confirmed conversations without duplicates', (
    fixture,
  ) async {
    final peers = <_Account>[];

    // Each peer is a genuinely registered emulator account.
    for (var index = 0; index < 31; index++) {
      peers.add(await _registerAccount(fixture));
    }

    final owner = await _registerAccount(fixture);

    await _withService(fixture, (service) async {
      final expectedIds = <String>{};

      for (final peer in peers) {
        await _addContact(fixture, peer.sentryId);

        final conversation = await _initializeConversation(
          service,
          peer.sentryId,
        );

        expect(conversation.containsParticipant(owner.uid), isTrue);

        expect(conversation.containsParticipant(peer.uid), isTrue);

        expect(expectedIds.add(conversation.id), isTrue);
      }

      expect(expectedIds.length, 31);

      // First page uses the standard server read.
      final firstResult = await service.listConversations();

      expect(firstResult.isSuccess, isTrue, reason: firstResult.message);

      final first = firstResult.data!;

      expect(first.conversations.length, 30);

      expect(first.mayHaveMore, isTrue);

      expect(first.nextCursor, isNotNull);

      // Second page exercises the native snapshot cursor.
      final secondResult = await service.listConversations(
        after: first.nextCursor,
      );

      expect(secondResult.isSuccess, isTrue, reason: secondResult.message);

      final second = secondResult.data!;

      expect(second.conversations.length, 1);

      expect(second.mayHaveMore, isFalse);

      expect(second.nextCursor, isNull);

      final combined = [...first.conversations, ...second.conversations];

      expect(combined.length, 31);

      expect(
        combined.map((conversation) => conversation.id).toSet(),
        expectedIds,
      );

      _expectOrdered(combined);

      // A live window must issue a compatible cursor.
      final observedResult = await service.watchConversations().first.timeout(
        _observationTimeout,
      );

      expect(observedResult.isSuccess, isTrue, reason: observedResult.message);

      final observed = observedResult.data!;

      expect(observed.conversations, orderedEquals(first.conversations));

      expect(observed.nextCursor, isNotNull);

      final fromLiveCursor = await service.listConversations(
        after: observed.nextCursor,
      );

      expect(fromLiveCursor.isSuccess, isTrue, reason: fromLiveCursor.message);

      expect(
        fromLiveCursor.data!.conversations,
        orderedEquals(second.conversations),
      );
    });
  }, timeout: const Duration(minutes: 8));
}
