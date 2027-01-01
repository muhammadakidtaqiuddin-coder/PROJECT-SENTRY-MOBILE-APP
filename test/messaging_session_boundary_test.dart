import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_sentry_mobile_app/models/auth_result.dart';
import 'package:project_sentry_mobile_app/models/conversation.dart';
import 'package:project_sentry_mobile_app/models/message.dart';
import 'package:project_sentry_mobile_app/models/messaging_result.dart';
import 'package:project_sentry_mobile_app/navigation/messaging_session_boundary.dart';
import 'package:project_sentry_mobile_app/providers/auth_controller.dart';
import 'package:project_sentry_mobile_app/providers/messaging_scope.dart';
import 'package:project_sentry_mobile_app/services/auth_service.dart';
import 'package:project_sentry_mobile_app/services/conversation_service.dart';
import 'package:project_sentry_mobile_app/services/message_service.dart';

const _alice = 'test-alice';
const _bob = 'test-bob';
const _aliceId = 'SNT-ABCD-EFGH-JKLM';
const _bobId = 'SNT-NPQR-STUV-WXYZ';
final _time = DateTime.utc(2027, 1, 1, 1);
final _conversation = Conversation(
  id: Conversation.canonicalId(_aliceId, _bobId),
  participantUids: const [_alice, _bob],
  participantSentryIds: const [_aliceId, _bobId],
  createdBy: _alice,
  createdAt: _time,
  updatedAt: _time,
  lastMessageId: null,
);

Message _message({String id = 'message-001', String text = 'Synthetic text'}) =>
    Message(
      id: id,
      conversationId: _conversation.id,
      senderUid: _alice,
      text: text,
      type: Message.textType,
      createdAt: _time,
    );

final class _Auth implements AuthService {
  final events = StreamController<AuthUser?>.broadcast(sync: true);
  AuthUser? _user;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get authStateChanges => events.stream;

  void emit(String? uid) {
    _user = uid == null ? null : AuthUser(uid: uid);
    events.add(_user);
  }

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
  }) async =>
      const AuthResult.failure(code: 'unknown', description: 'Not used');

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async =>
      const AuthResult.failure(code: 'unknown', description: 'Not used');

  @override
  Future<AuthResult> sendPasswordReset({required String email}) async =>
      const AuthResult.success();

  @override
  Future<AuthResult> signOut() async {
    emit(null);
    return const AuthResult.success();
  }
}

final class _Conversations implements ConversationService {
  final observers = <StreamController<MessagingResult<ConversationPage>>>[];
  int cancellations = 0;

  @override
  Stream<MessagingResult<ConversationPage>> watchConversations() {
    final controller =
        StreamController<MessagingResult<ConversationPage>>.broadcast(
          sync: true,
          onCancel: () {
            cancellations++;
          },
        );
    observers.add(controller);
    return controller.stream;
  }

  void emit(List<Conversation> records) => observers.last.add(
    MessagingResult<ConversationPage>.success(
      ConversationPage(conversations: records),
    ),
  );

  @override
  Future<MessagingResult<Conversation>> getOrCreateDirectConversation({
    required String sentryId,
  }) async => MessagingResult<Conversation>.success(_conversation);

  @override
  Future<MessagingResult<Conversation>> getConversation({
    required String conversationId,
  }) async => MessagingResult<Conversation>.success(_conversation);

  @override
  Future<MessagingResult<ConversationPage>> listConversations({
    ConversationCursor? after,
  }) async => MessagingResult<ConversationPage>.success(
    ConversationPage(conversations: []),
  );

  Future<void> close() async {
    for (final observer in observers) {
      if (!observer.isClosed) await observer.close();
    }
  }
}

final class _Messages implements MessageService {
  final observers = <StreamController<MessagingResult<MessagePage>>>[];
  int cancellations = 0;
  Completer<MessagingResult<Message>>? sendGate;
  String? lastMessageId;
  String? lastText;

  @override
  Stream<MessagingResult<MessagePage>> watchMessages({
    required String conversationId,
  }) {
    final controller = StreamController<MessagingResult<MessagePage>>.broadcast(
      sync: true,
      onCancel: () {
        cancellations++;
      },
    );
    observers.add(controller);
    return controller.stream;
  }

  void emit(List<Message> records) => observers.last.add(
    MessagingResult<MessagePage>.success(
      MessagePage(conversationId: _conversation.id, messages: records),
    ),
  );

  @override
  Future<MessagingResult<Message>> sendTextMessage({
    required String conversationId,
    required String messageId,
    required String text,
  }) async {
    lastMessageId = messageId;
    lastText = text;
    final gate = sendGate;
    if (gate != null) return gate.future;
    return MessagingResult<Message>.success(
      _message(id: messageId, text: text),
    );
  }

  @override
  Future<MessagingResult<Message>> getMessage({
    required String conversationId,
    required String messageId,
  }) async => MessagingResult<Message>.failure('message-not-found');

  @override
  Future<MessagingResult<MessagePage>> listMessages({
    required String conversationId,
    MessageCursor? after,
  }) async => MessagingResult<MessagePage>.success(
    MessagePage(conversationId: conversationId, messages: []),
  );

  Future<void> close() async {
    for (final observer in observers) {
      if (!observer.isClosed) await observer.close();
    }
  }
}

final class _Harness {
  final authService = _Auth();
  late final auth = AuthController(service: authService);
  final conversations = _Conversations();
  final messages = _Messages();
  late MessagingScope scope;
  int reactiveBuilds = 0;
  int readBuilds = 0;

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MessagingSessionBoundary(
          authController: auth,
          conversationService: conversations,
          messageService: messages,
          child: Column(
            children: [
              Builder(
                builder: (context) {
                  readBuilds++;
                  MessagingScope.read(context);
                  return const SizedBox();
                },
              ),
              Builder(
                builder: (context) {
                  reactiveBuilds++;
                  scope = MessagingScope.of(context);
                  return Text(
                    '${scope.conversations.state.items.length}:${scope.messages.state.items.length}',
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> signIn(WidgetTester tester, [String uid = _alice]) async {
    authService.emit(uid);
    await tester.pump();
    await tester.pump();
  }

  Future<void> open(WidgetTester tester) async {
    await signIn(tester);
    conversations.emit([_conversation]);
    await scope.messages.openConversation(_conversation);
    messages.emit([_message()]);
    await tester.pump();
  }

  void expectCleared() {
    expect(scope.conversations.activeUid, isNull);
    expect(scope.conversations.state.items, isEmpty);
    expect(scope.messages.activeUid, isNull);
    expect(scope.messages.conversationId, isNull);
    expect(scope.messages.state.items, isEmpty);
    expect(scope.messages.pendingMessages, isEmpty);
  }

  Future<void> close() async {
    auth.dispose();
    if (!authService.events.isClosed) await authService.events.close();
    await conversations.close();
    await messages.close();
  }
}

void main() {
  void scenario(
    String name,
    Future<void> Function(WidgetTester, _Harness) run,
  ) {
    testWidgets(name, (tester) async {
      final h = _Harness();
      try {
        await h.mount(tester);
        await run(tester, h);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await h.close();
      }
    });
  }

  testWidgets('MCT-63: Missing scope has controlled lookup behaviour', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (value) {
          context = value;
          return const SizedBox();
        },
      ),
    );
    expect(MessagingScope.maybeOf(context), isNull);
    expect(() => MessagingScope.of(context), throwsFlutterError);
    expect(() => MessagingScope.read(context), throwsFlutterError);
  });

  scenario(
    'MCT-64: Scope observes both controllers and read does not subscribe',
    (tester, h) async {
      expect(h.scope.conversations.state.isIdle, isTrue);
      expect(h.scope.messages.state.isIdle, isTrue);
      expect(h.conversations.observers, isEmpty);
      expect(h.messages.observers, isEmpty);
      final readBuilds = h.readBuilds;
      await h.signIn(tester);
      expect(h.scope.conversations.activeUid, _alice);
      expect(h.scope.messages.activeUid, _alice);
      expect(h.conversations.observers.length, 1);
      final beforeConversations = h.reactiveBuilds;
      h.conversations.emit([_conversation]);
      await tester.pump();
      expect(h.reactiveBuilds, greaterThan(beforeConversations));
      expect(find.text('1:0'), findsOneWidget);
      await h.scope.messages.openConversation(_conversation);
      await tester.pump();
      final beforeMessages = h.reactiveBuilds;
      h.messages.emit([_message()]);
      await tester.pump();
      expect(h.reactiveBuilds, greaterThan(beforeMessages));
      expect(find.text('1:1'), findsOneWidget);
      expect(h.readBuilds, readBuilds);
    },
  );

  scenario(
    'MCT-65: Same UID and auth operation updates preserve the selected view',
    (tester, h) async {
      await h.open(tester);
      final conversations = h.scope.conversations;
      final messages = h.scope.messages;
      h.authService.emit(_alice);
      await h.auth.sendPasswordReset(email: 'synthetic@example.test');
      await tester.pump();
      expect(h.scope.conversations, same(conversations));
      expect(h.scope.messages, same(messages));
      expect(messages.conversationId, _conversation.id);
      expect(messages.state.items, [_message()]);
      expect(h.conversations.observers.length, 1);
      expect(h.messages.observers.length, 1);
    },
  );

  scenario(
    'MCT-66: Sign-out and same-account reauthentication invalidate pending sends',
    (tester, h) async {
      await h.open(tester);
      final gate = Completer<MessagingResult<Message>>();
      h.messages.sendGate = gate;
      final operation = h.scope.messages.sendText(
        text: 'Pending synthetic text',
      );
      expect(h.scope.messages.pendingMessages.length, 1);
      final pending = h.scope.messages.pendingMessages.single;
      h.authService.emit(null);
      h.expectCleared();
      await h.signIn(tester);
      expect(h.scope.messages.activeUid, _alice);
      expect(h.scope.messages.conversationId, isNull);
      gate.complete(
        MessagingResult<Message>.success(
          _message(id: pending.id, text: pending.text),
        ),
      );
      final result = await operation;
      expect(result.errorCode, 'session-changed');
      expect(result.data, isNull);
      expect(h.scope.messages.state.items, isEmpty);
      expect(h.scope.messages.pendingMessages, isEmpty);
      expect(h.conversations.observers.length, 2);
      expect(h.messages.cancellations, 1);
    },
  );

  scenario(
    'MCT-67: Direct account switch clears both histories before new observation',
    (tester, h) async {
      await h.open(tester);
      h.authService.emit(_bob);
      expect(h.scope.conversations.activeUid, _bob);
      expect(h.scope.messages.activeUid, _bob);
      expect(h.scope.conversations.state.items, isEmpty);
      expect(h.scope.messages.state.items, isEmpty);
      expect(h.scope.messages.conversationId, isNull);
      await tester.pump();
      await tester.pump();
      expect(h.conversations.observers.length, 2);
      h.conversations.emit([]);
      await tester.pump();
      expect(h.scope.conversations.state.isEmpty, isTrue);
      expect(h.messages.cancellations, 1);
    },
  );

  scenario('MCT-68: Authentication error clears both account-specific states', (
    tester,
    h,
  ) async {
    await h.open(tester);
    h.authService.events.addError(StateError('Synthetic auth error'));
    expect(h.auth.sessionStatus, AuthSessionStatus.unavailable);
    h.expectCleared();
    await tester.pump();
    expect(h.conversations.cancellations, 1);
    expect(h.messages.cancellations, 1);
  });

  scenario(
    'MCT-69: Authentication stream completion invalidates both controllers',
    (tester, h) async {
      await h.open(tester);
      await h.authService.events.close();
      expect(h.auth.sessionStatus, AuthSessionStatus.unavailable);
      expect(h.auth.currentUser, isNull);
      h.expectCleared();
      await tester.pump();
      expect(h.conversations.cancellations, 1);
      expect(h.messages.cancellations, 1);
    },
  );

  scenario(
    'MCT-70: Replacement dependencies dispose old controllers and detach auth',
    (tester, h) async {
      await h.open(tester);
      final oldConversations = h.scope.conversations;
      final oldMessages = h.scope.messages;
      final replacement = _Harness();
      try {
        await replacement.mount(tester);
        expect(replacement.scope.conversations, isNot(same(oldConversations)));
        expect(replacement.scope.messages, isNot(same(oldMessages)));
        expect(oldConversations.activeUid, isNull);
        expect(oldMessages.activeUid, isNull);
        expect(oldMessages.state.items, isEmpty);
        h.authService.emit(_bob);
        expect(replacement.scope.conversations.activeUid, isNull);
        expect(replacement.scope.messages.activeUid, isNull);
        await replacement.signIn(tester, _bob);
        expect(replacement.scope.conversations.activeUid, _bob);
        expect(replacement.scope.messages.activeUid, _bob);
        expect(h.conversations.cancellations, 1);
        expect(h.messages.cancellations, 1);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await replacement.close();
      }
    },
  );

  scenario(
    'MCT-71: Boundary disposal releases subscriptions without owning services',
    (tester, h) async {
      await h.open(tester);
      final oldConversations = h.scope.conversations;
      final oldMessages = h.scope.messages;
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(oldConversations.activeUid, isNull);
      expect(oldMessages.activeUid, isNull);
      expect(oldMessages.state.items, isEmpty);
      expect(h.conversations.cancellations, 1);
      expect(h.messages.cancellations, 1);
      expect(h.conversations.observers.single.isClosed, isFalse);
      expect(h.messages.observers.single.isClosed, isFalse);
      h.authService.emit(null);
      expect(h.auth.isAuthenticated, isFalse);
      await h.mount(tester);
      await h.signIn(tester);
      expect(h.conversations.observers.length, 2);
      expect(h.scope.conversations, isNot(same(oldConversations)));
    },
  );
}
