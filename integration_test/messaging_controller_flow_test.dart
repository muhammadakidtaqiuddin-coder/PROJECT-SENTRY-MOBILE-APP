import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:project_sentry_mobile_app/main.dart' show MyApp;
import 'package:project_sentry_mobile_app/models/auth_result.dart';
import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/navigation/auth_gate.dart';
import 'package:project_sentry_mobile_app/providers/auth_scope.dart';
import 'package:project_sentry_mobile_app/providers/messaging_scope.dart';
import 'package:project_sentry_mobile_app/services/auth_service.dart';
import 'package:project_sentry_mobile_app/services/firebase_message_service.dart';

import 'support/emulator_fixture.dart';

typedef _Account = ({String email, String uid, String sentryId});
typedef _Pair = ({_Account owner, _Account peer});

Future<_Account> _register(EmulatorFixture fixture) async {
  final email = await fixture.account();
  final sentryId = await fixture.register();
  return (email: email, uid: fixture.uid, sentryId: sentryId);
}

Future<void> _add(EmulatorFixture fixture, _Account peer) async {
  final result = await fixture.contacts.addContact(sentryId: peer.sentryId);
  expect(result.isSuccess, isTrue, reason: result.message);
}

Future<_Pair> _pair(EmulatorFixture fixture) async {
  final peer = await _register(fixture);
  final owner = await _register(fixture);
  await _add(fixture, peer);
  return (owner: owner, peer: peer);
}

T _success<T extends Object>(MessagingResult<T> result) {
  expect(
    result.isSuccess,
    isTrue,
    reason: '${result.errorCode}: ${result.message}',
  );
  return result.data!;
}

// Native operations are executed outside fake-time widget test scheduling.
Future<T> _native<T extends Object>(
  WidgetTester tester,
  Future<T> Function() operation,
) async {
  final value = await tester.runAsync(operation);
  expect(value, isNotNull, reason: 'Native operation did not return a value.');
  return value!;
}

// Pump real frames while waiting for bounded asynchronous state changes.
// Do not use pumpAndSettle: authentication/loading animations can be ongoing.
Future<void> _wait(
  WidgetTester tester,
  bool Function() predicate,
  String label,
) async {
  final timer = Stopwatch()..start();
  while (timer.elapsed < const Duration(seconds: 30)) {
    await tester.pump();
    if (predicate()) return;
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
  }
  fail('Timed out waiting for $label.');
}

BuildContext _context(WidgetTester tester) =>
    tester.element(find.byType(AuthGate));

MessagingScope _scope(WidgetTester tester) =>
    MessagingScope.read(_context(tester));

Future<MessagingScope> _mount(
  WidgetTester tester,
  EmulatorFixture fixture,
) async {
  await tester.pumpWidget(
    MyApp(
      authService: FirebaseAuthService(firebaseAuth: fixture.auth),
      profileService: fixture.profiles(),
      contactService: fixture.contacts,
      enableFirebaseMessaging: true,
    ),
  );
  await tester.pump();
  expect(find.byType(MessagingScope), findsOneWidget);
  return _scope(tester);
}

Future<void> _readyFor(
  WidgetTester tester,
  MessagingScope scope,
  String uid,
) async {
  await _wait(
    tester,
    () =>
        scope.conversations.activeUid == uid &&
        scope.messages.activeUid == uid &&
        scope.conversations.state.isReady,
    'confirmed conversations for authenticated account',
  );
}

Future<void> _signOut(WidgetTester tester, MessagingScope scope) async {
  final auth = AuthScope.read(_context(tester));
  final result = await _native(tester, auth.signOut);
  expect(result.isSuccess, isTrue, reason: result.message);
  await _wait(
    tester,
    () =>
        auth.sessionStatus == AuthSessionStatus.unauthenticated &&
        scope.conversations.activeUid == null &&
        scope.messages.activeUid == null,
    'sign-out and controller invalidation',
  );
  expect(scope.conversations.state.items, isEmpty);
  expect(scope.messages.state.items, isEmpty);
  expect(scope.messages.pendingMessages, isEmpty);
  expect(scope.messages.conversationId, isNull);
  // The root boundary remains mounted across navigation resets.
  expect(_scope(tester).conversations, same(scope.conversations));
  expect(_scope(tester).messages, same(scope.messages));
}

Future<void> _signIn(
  WidgetTester tester,
  MessagingScope scope,
  _Account account,
) async {
  final auth = AuthScope.read(_context(tester));
  final result = await _native(
    tester,
    () => auth.signIn(email: account.email, password: EmulatorFixture.password),
  );
  expect(result.isSuccess, isTrue, reason: result.message);
  await _readyFor(tester, scope, account.uid);
}

Future<Conversation> _create(
  WidgetTester tester,
  MessagingScope scope,
  _Account peer,
) async {
  final result = await _native(
    tester,
    () => scope.conversations.getOrCreateConversation(sentryId: peer.sentryId),
  );
  final conversation = _success(result);
  await _wait(
    tester,
    () => scope.conversations.state.items.any(
      (item) => item.id == conversation.id,
    ),
    'observed conversation',
  );
  return conversation;
}

Future<void> _open(
  WidgetTester tester,
  MessagingScope scope,
  Conversation conversation,
) async {
  await tester.runAsync(() => scope.messages.openConversation(conversation));
  await _wait(
    tester,
    () =>
        scope.messages.conversationId == conversation.id &&
        scope.messages.state.isReady,
    'confirmed message history',
  );
}

Future<Message> _send(
  WidgetTester tester,
  MessagingScope scope,
  String text,
) async {
  final result = await _native(
    tester,
    () => scope.messages.sendText(text: text),
  );
  final message = _success(result);
  await _wait(
    tester,
    () => scope.messages.state.items.contains(message),
    'confirmed sent message',
  );
  expect(scope.messages.pendingMessages, isEmpty);
  return message;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    const useEmulators = bool.fromEnvironment('SENTRY_USE_EMULATORS');
    if (!kDebugMode || appFlavor != 'acceptance' || !useEmulators) {
      throw StateError(
        'Controller integration requires debug acceptance emulator mode.',
      );
    }
    await EmulatorFixture.initialize();
  });

  void scenario(
    String name,
    Future<void> Function(WidgetTester, EmulatorFixture) run, {
    Duration timeout = const Duration(minutes: 3),
  }) {
    testWidgets(name, (tester) async {
      final fixture = EmulatorFixture();
      await tester.runAsync(fixture.auth.signOut);
      try {
        await run(tester, fixture);
      } finally {
        // Remove the app before signing out or starting another scenario.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.runAsync(fixture.auth.signOut);
      }
      expect(tester.takeException(), isNull);
    }, timeout: Timeout(timeout));
  }

  scenario('MCI-01: Root scope activates and persists a controller send', (
    tester,
    fixture,
  ) async {
    final pair = await _native(tester, () => _pair(fixture));
    await tester.runAsync(fixture.auth.signOut);
    final scope = await _mount(tester, fixture);
    final auth = AuthScope.read(_context(tester));
    await _wait(
      tester,
      () => auth.sessionStatus == AuthSessionStatus.unauthenticated,
      'initial unauthenticated state',
    );
    expect(scope.conversations.activeUid, isNull);
    expect(scope.messages.activeUid, isNull);
    await _signIn(tester, scope, pair.owner);
    expect(scope.conversations.state.isEmpty, isTrue);
    final conversation = await _create(tester, scope, pair.peer);
    await _open(tester, scope, conversation);
    expect(scope.messages.state.isEmpty, isTrue);
    final sent = await _send(
      tester,
      scope,
      '  Synthetic controller message.  ',
    );
    expect(sent.senderUid, pair.owner.uid);
    expect(sent.id, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(sent.text, '  Synthetic controller message.  ');
    await _wait(
      tester,
      () => scope.conversations.state.items.any(
        (item) =>
            item.id == conversation.id &&
            item.lastMessageId == sent.id &&
            item.updatedAt == sent.createdAt,
      ),
      'confirmed parent activity',
    );
    final snapshot = await _native(
      tester,
      () => fixture.db
          .collection('conversations')
          .doc(conversation.id)
          .collection('messages')
          .doc(sent.id)
          .get(const GetOptions(source: Source.server)),
    );
    expect(snapshot.exists, isTrue);
    expect(snapshot.metadata.isFromCache, isFalse);
    expect(snapshot.metadata.hasPendingWrites, isFalse);
    expect(
      Message.fromFirestore(
        id: snapshot.id,
        conversationId: conversation.id,
        data: snapshot.data()!,
      ),
      sent,
    );
  });

  scenario(
    'MCI-02: Sign-out, same-account reauthentication and participant isolation',
    (tester, fixture) async {
      final outsider = await _native(tester, () => _register(fixture));
      final pair = await _native(tester, () => _pair(fixture));
      final scope = await _mount(tester, fixture);
      await _readyFor(tester, scope, pair.owner.uid);
      final conversation = await _create(tester, scope, pair.peer);
      await _open(tester, scope, conversation);
      final original = await _send(tester, scope, 'Owner message');
      await _signOut(tester, scope);
      await _signIn(tester, scope, pair.owner);
      expect(scope.messages.conversationId, isNull);
      expect(scope.messages.state.items, isEmpty);
      await _open(tester, scope, conversation);
      expect(scope.messages.state.items, [original]);
      await _signOut(tester, scope);
      await _signIn(tester, scope, pair.peer);
      expect(scope.messages.conversationId, isNull);
      final peerConversation = scope.conversations.state.items.single;
      expect(peerConversation.id, conversation.id);
      await _open(tester, scope, peerConversation);
      expect(scope.messages.state.items, [original]);
      final reply = await _send(tester, scope, 'Peer reply');
      expect(reply.senderUid, pair.peer.uid);
      expect(scope.messages.state.items.toSet(), {original, reply});
      await _signOut(tester, scope);
      await _signIn(tester, scope, outsider);
      expect(scope.conversations.state.isEmpty, isTrue);
      await tester.runAsync(
        () => scope.messages.openConversation(conversation),
      );
      expect(scope.messages.state.errorCode, 'permission-denied');
      expect(scope.messages.conversationId, isNull);
      expect(scope.messages.state.items, isEmpty);
      expect(scope.messages.pendingMessages, isEmpty);
    },
  );

  scenario('MCI-03: Conversation switching isolates confirmed histories', (
    tester,
    fixture,
  ) async {
    final first = await _native(tester, () => _register(fixture));
    final second = await _native(tester, () => _register(fixture));
    final owner = await _native(tester, () async {
      final account = await _register(fixture);
      await _add(fixture, first);
      await _add(fixture, second);
      return account;
    });
    final scope = await _mount(tester, fixture);
    await _readyFor(tester, scope, owner.uid);
    final a = await _create(tester, scope, first);
    final b = await _create(tester, scope, second);
    await _open(tester, scope, a);
    final sentA = await _send(tester, scope, 'First conversation');
    await _open(tester, scope, b);
    expect(scope.messages.state.isEmpty, isTrue);
    final sentB = await _send(tester, scope, 'Second conversation');
    expect(scope.messages.state.items, [sentB]);
    await _open(tester, scope, a);
    expect(scope.messages.state.items, [sentA]);
    expect(scope.messages.pendingMessages, isEmpty);
    scope.messages.closeConversation();
    expect(scope.messages.state.isIdle, isTrue);
    expect(scope.messages.state.items, isEmpty);
    expect(scope.messages.conversationId, isNull);
    await tester.pump();
  });

  scenario(
    'MCI-04: Native history pagination retains older messages after a live send',
    (tester, fixture) async {
      final pair = await _native(tester, () => _pair(fixture));
      final scope = await _mount(tester, fixture);
      await _readyFor(tester, scope, pair.owner.uid);
      final conversation = await _create(tester, scope, pair.peer);
      // Seed using the real authenticated service, not privileged writes.
      final seeded = await _native(tester, () async {
        final service = FirebaseMessageService(
          auth: fixture.auth,
          firestore: fixture.db,
        );
        try {
          final messages = <Message>[];
          for (var i = 0; i < 51; i++) {
            messages.add(
              _success(
                await service.sendTextMessage(
                  conversationId: conversation.id,
                  messageId: 'seed-${i.toString().padLeft(3, '0')}',
                  text: 'Synthetic history $i',
                ),
              ),
            );
          }
          return messages;
        } finally {
          await service.close();
        }
      });
      await _open(tester, scope, conversation);
      expect(scope.messages.state.items.length, 50);
      expect(scope.messages.state.canLoadMore, isTrue);
      await tester.runAsync(scope.messages.loadMore);
      expect(scope.messages.state.items.toSet(), seeded.toSet());
      expect(scope.messages.state.items.length, 51);
      expect(scope.messages.state.mayHaveMore, isFalse);
      // Use a separate authenticated service instance so the controller can
      // learn about this write only through its real Firestore observation.
      final sent = await _native(tester, () async {
        final service = FirebaseMessageService(
          auth: fixture.auth,
          firestore: fixture.db,
        );
        try {
          return _success(
            await service.sendTextMessage(
              conversationId: conversation.id,
              messageId: 'after-pagination',
              text: 'Message after history pagination',
            ),
          );
        } finally {
          await service.close();
        }
      });
      // Parent activity independently confirms delivery of the latest write.
      await _wait(
        tester,
        () => scope.conversations.state.items.any(
          (item) => item.id == conversation.id && item.lastMessageId == sent.id,
        ),
        'live parent activity after pagination',
      );
      // No controller send result is available for this message: the new
      // record must come from the real message observation.
      await _wait(
        tester,
        () =>
            scope.messages.state.items.length == 52 &&
            !scope.messages.state.hasHistoryGap,
        'merged confirmed history',
      );
      final expected = {...seeded, sent};
      expect(scope.messages.state.items.toSet(), expected);
      expect(scope.messages.state.items.length, 52);
      expect(scope.messages.state.mayHaveMore, isFalse);
      final items = scope.messages.state.items;
      for (var i = 1; i < items.length; i++) {
        final previous = items[i - 1];
        final current = items[i];
        final time = previous.createdAt.compareTo(current.createdAt);
        expect(
          time > 0 || (time == 0 && previous.id.compareTo(current.id) > 0),
          isTrue,
        );
      }
    },
    timeout: const Duration(minutes: 8),
  );
}
