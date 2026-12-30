import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/services/firebase_conversation_service.dart';
import 'package:project_sentry_mobile_app/services/firebase_message_service.dart';
import 'package:project_sentry_mobile_app/services/message_service.dart';

import 'support/emulator_fixture.dart';

// ==========================================
// SYNTHETIC ACCOUNT FIXTURES
// ==========================================

typedef _Account = ({String email, String uid, String sentryId});

typedef _ConversationFixture = ({
  _Account owner,
  _Account peer,
  Conversation conversation,
});

const _observationTimeout = Duration(seconds: 30);

Future<_Account> _registerAccount(EmulatorFixture fixture) async {
  final email = await fixture.account();

  final sentryId = await fixture.register();

  return (email: email, uid: fixture.uid, sentryId: sentryId);
}

T _requireSuccess<T extends Object>(MessagingResult<T> result) {
  expect(
    result.isSuccess,
    isTrue,
    reason: '${result.errorCode}: ${result.message}',
  );

  expect(result.data, isNotNull);

  return result.data!;
}

void _expectFailure<T extends Object>(MessagingResult<T> result, String code) {
  expect(result.isFailure, isTrue);

  expect(result.errorCode, code);

  expect(result.data, isNull);
}

Future<_ConversationFixture> _prepareConversation(
  EmulatorFixture fixture,
) async {
  final peer = await _registerAccount(fixture);

  final owner = await _registerAccount(fixture);

  final contact = await fixture.contacts.addContact(sentryId: peer.sentryId);

  expect(contact.isSuccess, isTrue, reason: contact.message);

  final service = FirebaseConversationService(
    auth: fixture.auth,
    firestore: fixture.db,
  );

  try {
    final conversation = _requireSuccess(
      await service.getOrCreateDirectConversation(sentryId: peer.sentryId),
    );

    expect(conversation.containsParticipant(owner.uid), isTrue);

    expect(conversation.containsParticipant(peer.uid), isTrue);

    expect(conversation.lastMessageId, isNull);

    return (owner: owner, peer: peer, conversation: conversation);
  } finally {
    await service.close();
  }
}

// ==========================================
// MESSAGE SERVICE UTILITIES
// ==========================================

Future<void> _withMessages(
  EmulatorFixture fixture,
  Future<void> Function(FirebaseMessageService service) run,
) async {
  final service = FirebaseMessageService(
    auth: fixture.auth,
    firestore: fixture.db,
  );

  try {
    await run(service);
  } finally {
    await service.close();
  }
}

Future<Message> _send(
  FirebaseMessageService service, {
  required String conversationId,
  required String messageId,
  required String text,
}) async {
  return _requireSuccess(
    await service.sendTextMessage(
      conversationId: conversationId,
      messageId: messageId,
      text: text,
    ),
  );
}

Future<MessagePage> _history(
  FirebaseMessageService service,
  String conversationId, {
  MessageCursor? after,
}) async {
  return _requireSuccess(
    await service.listMessages(conversationId: conversationId, after: after),
  );
}

// ==========================================
// SERVER CONFIRMATION UTILITIES
// ==========================================

Future<Conversation> _readConfirmedParent(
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

Future<Message> _readConfirmedMessage(
  EmulatorFixture fixture,
  String conversationId,
  String messageId,
) async {
  final snapshot = await fixture.db
      .collection('conversations')
      .doc(conversationId)
      .collection('messages')
      .doc(messageId)
      .get(const GetOptions(source: Source.server));

  expect(snapshot.exists, isTrue);
  expect(snapshot.metadata.isFromCache, isFalse);
  expect(snapshot.metadata.hasPendingWrites, isFalse);

  final data = snapshot.data()!;

  expect(data.keys.toSet(), {'senderUid', 'text', 'type', 'createdAt'});

  expect(data['createdAt'], isA<Timestamp>());

  return Message.fromFirestore(
    id: snapshot.id,
    conversationId: conversationId,
    data: data,
  );
}

// ==========================================
// OBSERVATION UTILITIES
// ==========================================

Future<MessagePage> _awaitPage(
  StreamIterator<MessagingResult<MessagePage>> iterator,
  bool Function(MessagePage page) matches,
) async {
  while (await iterator.moveNext().timeout(_observationTimeout)) {
    final page = _requireSuccess(iterator.current);

    if (matches(page)) {
      return page;
    }
  }

  throw StateError('Observation ended before the expected page arrived.');
}

void _expectOrdered(List<Message> messages) {
  for (var index = 1; index < messages.length; index++) {
    final previous = messages[index - 1];

    final current = messages[index];

    final timeOrder = previous.createdAt.compareTo(current.createdAt);

    expect(
      timeOrder > 0 ||
          (timeOrder == 0 && previous.id.compareTo(current.id) > 0),
      isTrue,
      reason: 'Message ordering is inconsistent.',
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
        'Message integration tests require '
        'the debug acceptance flavour and emulator mode.',
      );
    }

    await EmulatorFixture.initialize();
  });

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
  // MVI-01: UNAUTHENTICATED OPERATIONS
  // ==========================================

  scenario('MVI-01: Rejects unauthenticated message operations', (
    fixture,
  ) async {
    final conversationId = Conversation.canonicalId(
      'SNT-ABCD-EFGH-JKLM',
      'SNT-NPQR-STUV-WXYZ',
    );

    await _withMessages(fixture, (service) async {
      _expectFailure(
        await service.sendTextMessage(
          conversationId: conversationId,
          messageId: 'message-001',
          text: 'Synthetic message',
        ),
        'unauthenticated',
      );

      _expectFailure(
        await service.getMessage(
          conversationId: conversationId,
          messageId: 'message-001',
        ),
        'unauthenticated',
      );

      _expectFailure(
        await service.listMessages(conversationId: conversationId),
        'unauthenticated',
      );

      _expectFailure(
        await service
            .watchMessages(conversationId: conversationId)
            .first
            .timeout(_observationTimeout),
        'unauthenticated',
      );
    });
  });

  // ==========================================
  // MVI-02: ATOMIC MESSAGE PERSISTENCE
  // ==========================================

  scenario('MVI-02: Persists message and parent activity atomically', (
    fixture,
  ) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    await _withMessages(fixture, (service) async {
      final initial = await _history(service, id);

      expect(initial.isEmpty, isTrue);

      const text = '  Preserve original text.  ';

      final sent = await _send(
        service,
        conversationId: id,
        messageId: 'message-001',
        text: text,
      );

      expect(sent.senderUid, setup.owner.uid);
      expect(sent.text, text);
      expect(sent.type, Message.textType);
      expect(sent.conversationId, id);

      final child = await _readConfirmedMessage(fixture, id, sent.id);

      final parent = await _readConfirmedParent(fixture, id);

      expect(child, sent);

      expect(parent.lastMessageId, sent.id);

      expect(parent.updatedAt, sent.createdAt);

      expect(parent.createdAt, setup.conversation.createdAt);

      expect(parent.createdBy, setup.conversation.createdBy);

      expect(parent.participantUids, setup.conversation.participantUids);

      expect(
        parent.participantSentryIds,
        setup.conversation.participantSentryIds,
      );

      final retrieved = _requireSuccess(
        await service.getMessage(conversationId: id, messageId: sent.id),
      );

      expect(retrieved, sent);

      final history = await _history(service, id);

      expect(history.messages, [sent]);
    });
  });

  // ==========================================
  // MVI-03: BIDIRECTIONAL MESSAGING
  // ==========================================

  scenario('MVI-03: Supports bidirectional messaging after contact removal', (
    fixture,
  ) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    late Message outgoing;

    late Message reply;

    await _withMessages(fixture, (service) async {
      outgoing = await _send(
        service,
        conversationId: id,
        messageId: 'owner-message',
        text: 'Message from the owner',
      );

      final removed = await fixture.contacts.removeContact(
        contactUid: setup.peer.uid,
      );

      expect(removed.isSuccess, isTrue, reason: removed.message);
    });

    await fixture.login(setup.peer.email);

    final peerContacts = await fixture.contacts.getContacts();

    expect(peerContacts.isSuccess, isTrue);
    expect(peerContacts.data, isEmpty);

    await _withMessages(fixture, (service) async {
      final received = _requireSuccess(
        await service.getMessage(conversationId: id, messageId: outgoing.id),
      );

      expect(received, outgoing);

      expect(received.isOutgoing(setup.peer.uid), isFalse);

      reply = await _send(
        service,
        conversationId: id,
        messageId: 'peer-reply',
        text: 'Reply from the peer',
      );

      expect(reply.senderUid, setup.peer.uid);

      _expectFailure(
        await service.sendTextMessage(
          conversationId: id,
          messageId: outgoing.id,
          text: outgoing.text,
        ),
        'message-id-conflict',
      );

      final parent = await _readConfirmedParent(fixture, id);

      expect(parent.lastMessageId, reply.id);
      expect(parent.updatedAt, reply.createdAt);
    });

    await fixture.login(setup.owner.email);

    await _withMessages(fixture, (service) async {
      final history = await _history(service, id);

      expect(history.messages.length, 2);

      expect(history.messages.toSet(), {outgoing, reply});

      _expectOrdered(history.messages);

      final received = _requireSuccess(
        await service.getMessage(conversationId: id, messageId: reply.id),
      );

      expect(received, reply);

      expect(received.isOutgoing(setup.owner.uid), isFalse);
    });
  });

  // ==========================================
  // MVI-04: STABLE MESSAGE ID RECONCILIATION
  // ==========================================

  scenario('MVI-04: Reuses stable IDs without changing parent activity', (
    fixture,
  ) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    await _withMessages(fixture, (service) async {
      final original = await _send(
        service,
        conversationId: id,
        messageId: 'stable-message',
        text: 'Original logical message',
      );

      final later = await _send(
        service,
        conversationId: id,
        messageId: 'later-message',
        text: 'A separate logical message',
      );

      final beforeRetry = await _readConfirmedParent(fixture, id);

      final retry = await _send(
        service,
        conversationId: id,
        messageId: original.id,
        text: original.text,
      );

      expect(retry, original);

      _expectFailure(
        await service.sendTextMessage(
          conversationId: id,
          messageId: original.id,
          text: 'Conflicting replacement',
        ),
        'message-id-conflict',
      );

      final afterRetry = await _readConfirmedParent(fixture, id);

      expect(afterRetry, beforeRetry);

      expect(afterRetry.lastMessageId, later.id);

      expect(afterRetry.updatedAt, later.createdAt);

      final history = await _history(service, id);

      expect(history.messages.length, 2);

      expect(history.messages.toSet(), {original, later});
    });
  });

  // ==========================================
  // MVI-05: UNRELATED ACCOUNT ISOLATION
  // ==========================================

  scenario('MVI-05: Prevents unrelated account message access', (
    fixture,
  ) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    await _withMessages(fixture, (service) async {
      await _send(
        service,
        conversationId: id,
        messageId: 'private-message',
        text: 'Synthetic private conversation',
      );
    });

    final outsider = await _registerAccount(fixture);

    expect(setup.conversation.containsParticipant(outsider.uid), isFalse);

    await _withMessages(fixture, (service) async {
      _expectFailure(
        await service.getMessage(
          conversationId: id,
          messageId: 'private-message',
        ),
        'permission-denied',
      );

      _expectFailure(
        await service.listMessages(conversationId: id),
        'permission-denied',
      );

      _expectFailure(
        await service.sendTextMessage(
          conversationId: id,
          messageId: 'unauthorized-message',
          text: 'Unauthorized test message',
        ),
        'permission-denied',
      );

      _expectFailure(
        await service
            .watchMessages(conversationId: id)
            .first
            .timeout(_observationTimeout),
        'permission-denied',
      );
    });

    await fixture.login(setup.owner.email);

    await _withMessages(fixture, (service) async {
      final history = await _history(service, id);

      expect(history.messages.length, 1);

      expect(history.messages.single.id, 'private-message');
    });
  });

  // ==========================================
  // MVI-06: CONCURRENT MESSAGE SENDING
  // ==========================================

  scenario('MVI-06: Reconciles concurrent sends without duplicate records', (
    fixture,
  ) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    await _withMessages(fixture, (service) async {
      final sameInstance = await Future.wait([
        service.sendTextMessage(
          conversationId: id,
          messageId: 'local-duplicate',
          text: 'One logical local message',
        ),
        service.sendTextMessage(
          conversationId: id,
          messageId: 'local-duplicate',
          text: 'One logical local message',
        ),
      ]);

      expect(sameInstance.where((result) => result.isSuccess).length, 1);

      expect(
        sameInstance
            .where((result) => result.errorCode == 'operation-in-progress')
            .length,
        1,
      );

      final secondService = FirebaseMessageService(
        auth: fixture.auth,
        firestore: fixture.db,
      );

      try {
        final crossInstance = await Future.wait([
          service.sendTextMessage(
            conversationId: id,
            messageId: 'shared-message',
            text: 'Shared logical message',
          ),
          secondService.sendTextMessage(
            conversationId: id,
            messageId: 'shared-message',
            text: 'Shared logical message',
          ),
        ]);

        final confirmed = await _send(
          service,
          conversationId: id,
          messageId: 'shared-message',
          text: 'Shared logical message',
        );

        for (final result in crossInstance) {
          if (result.isSuccess) {
            expect(result.data, confirmed);
          } else {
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

        final history = await _history(service, id);

        expect(history.messages.length, 2);

        expect(history.messages.map((message) => message.id).toSet(), {
          'local-duplicate',
          'shared-message',
        });

        final persisted = await _readConfirmedMessage(
          fixture,
          id,
          confirmed.id,
        );

        expect(persisted, confirmed);
      } finally {
        await secondService.close();
      }
    });
  });

  // ==========================================
  // MVI-07: REAL-TIME CONFIRMED OBSERVATION
  // ==========================================

  scenario('MVI-07: Observes confirmed message delivery', (fixture) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    await _withMessages(fixture, (service) async {
      final iterator = StreamIterator(
        service.watchMessages(conversationId: id),
      );

      try {
        final initial = await _awaitPage(iterator, (page) => page.isEmpty);

        expect(initial.isEmpty, isTrue);

        final first = await _send(
          service,
          conversationId: id,
          messageId: 'live-message-001',
          text: 'First observed message',
        );

        final firstPage = await _awaitPage(
          iterator,
          (page) => page.messages.any((message) => message.id == first.id),
        );

        expect(firstPage.messages, [first]);

        final second = await _send(
          service,
          conversationId: id,
          messageId: 'live-message-002',
          text: 'Second observed message',
        );

        final updated = await _awaitPage(
          iterator,
          (page) => page.messages.any((message) => message.id == second.id),
        );

        expect(updated.messages.length, 2);

        expect(updated.messages.toSet(), {first, second});

        _expectOrdered(updated.messages);

        final persisted = await _readConfirmedMessage(fixture, id, second.id);

        expect(
          updated.messages.firstWhere((message) => message.id == second.id),
          persisted,
        );
      } finally {
        await iterator.cancel();
      }
    });
  });

  // ==========================================
  // MVI-08: AUTHENTICATION LIFECYCLE
  // ==========================================

  scenario('MVI-08: Invalidates observations after sign-out', (fixture) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    await _withMessages(fixture, (service) async {
      final sent = await _send(
        service,
        conversationId: id,
        messageId: 'session-message',
        text: 'Session lifecycle message',
      );

      final iterator = StreamIterator(
        service.watchMessages(conversationId: id),
      );

      try {
        final initial = await _awaitPage(
          iterator,
          (page) => page.messages.any((message) => message.id == sent.id),
        );

        expect(initial.messages, [sent]);

        await fixture.auth.signOut();

        expect(await iterator.moveNext().timeout(_observationTimeout), isTrue);

        _expectFailure(iterator.current, 'session-changed');

        expect(await iterator.moveNext().timeout(_observationTimeout), isFalse);

        _expectFailure(
          await service.listMessages(conversationId: id),
          'unauthenticated',
        );
      } finally {
        await iterator.cancel();
      }

      await fixture.login(setup.owner.email);

      final fresh = await _history(service, id);

      expect(fresh.messages, [sent]);
    });
  });

  // ==========================================
  // MVI-09: NATIVE HISTORY PAGINATION
  // ==========================================

  scenario('MVI-09: Paginates 51 confirmed Firestore messages', (
    fixture,
  ) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    await _withMessages(fixture, (service) async {
      final expectedIds = <String>{};

      for (var index = 0; index < 51; index++) {
        final messageId = 'history-${index.toString().padLeft(3, '0')}';

        final sent = await _send(
          service,
          conversationId: id,
          messageId: messageId,
          text: 'Synthetic history message $index',
        );

        expect(sent.id, messageId);

        expectedIds.add(messageId);
      }

      final first = await _history(service, id);

      expect(first.messages.length, 50);
      expect(first.mayHaveMore, isTrue);
      expect(first.nextCursor, isNotNull);

      final second = await _history(service, id, after: first.nextCursor);

      expect(second.messages.length, 1);
      expect(second.mayHaveMore, isFalse);

      final combined = [...first.messages, ...second.messages];

      expect(combined.length, 51);

      expect(combined.map((message) => message.id).toSet(), expectedIds);

      _expectOrdered(combined);

      final iterator = StreamIterator(
        service.watchMessages(conversationId: id),
      );

      try {
        final observed = await _awaitPage(
          iterator,
          (page) => page.messages.length == 50,
        );

        expect(observed.messages, orderedEquals(first.messages));

        final fromLiveCursor = await _history(
          service,
          id,
          after: observed.nextCursor,
        );

        expect(fromLiveCursor.messages, orderedEquals(second.messages));
      } finally {
        await iterator.cancel();
      }

      final foreignService = FirebaseMessageService(
        auth: fixture.auth,
        firestore: fixture.db,
      );

      try {
        _expectFailure(
          await foreignService.listMessages(
            conversationId: id,
            after: first.nextCursor,
          ),
          'invalid-message-cursor',
        );
      } finally {
        await foreignService.close();
      }

      await fixture.auth.signOut();

      await fixture.login(setup.owner.email);

      _expectFailure(
        await service.listMessages(conversationId: id, after: first.nextCursor),
        'invalid-message-cursor',
      );
    });
  }, timeout: const Duration(minutes: 8));

  // ==========================================
  // MVI-10: INVALID INPUT AND MESSAGE ABSENCE
  // ==========================================

  scenario('MVI-10: Rejects invalid inputs without changing persistence', (
    fixture,
  ) async {
    final setup = await _prepareConversation(fixture);

    final id = setup.conversation.id;

    await _withMessages(fixture, (service) async {
      _expectFailure(
        await service.getMessage(
          conversationId: id,
          messageId: 'missing-message',
        ),
        'message-not-found',
      );

      _expectFailure(
        await service.sendTextMessage(
          conversationId: id,
          messageId: 'invalid/id',
          text: 'Valid synthetic text',
        ),
        'invalid-message-id',
      );

      _expectFailure(
        await service.sendTextMessage(
          conversationId: 'invalid-conversation',
          messageId: 'valid-message-id',
          text: 'Valid synthetic text',
        ),
        'invalid-conversation-id',
      );

      for (final text in ['', '   ', List.filled(2001, 'a').join()]) {
        _expectFailure(
          await service.sendTextMessage(
            conversationId: id,
            messageId: 'invalid-text-message',
            text: text,
          ),
          'invalid-message-text',
        );
      }

      final history = await _history(service, id);

      expect(history.isEmpty, isTrue);

      final parent = await _readConfirmedParent(fixture, id);

      expect(parent, setup.conversation);
    });
  });
}
