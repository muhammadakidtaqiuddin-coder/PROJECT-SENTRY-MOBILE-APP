import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/utils/date_time_utils.dart';

import 'package:project_sentry_mobile_app/models/user_model.dart';
import 'package:project_sentry_mobile_app/models/message_model.dart';
import 'package:project_sentry_mobile_app/models/conversation_model.dart';

import 'package:project_sentry_mobile_app/widgets/chats/unread_badge.dart';
import 'package:project_sentry_mobile_app/widgets/chats/conversation_tile.dart';
import 'package:project_sentry_mobile_app/widgets/chats/message_bubble.dart';
import 'package:project_sentry_mobile_app/widgets/chats/message_input_bar.dart';
import 'package:project_sentry_mobile_app/widgets/chats/chat_header.dart';

Future<void> launchWidget(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

  await tester.pumpAndSettle();
}

void main() {
  const contact = UserModel(
    id: 'user_002',
    displayName: 'Aisyah Rahman',
    email: 'aisyah@example.com',
    isOnline: true,
  );

  final timestamp = DateTime(2026, 12, 1, 10, 30);

  // ==========================================
  // GROUP 1: TIMESTAMP FORMATTING
  // ==========================================

  group('Date and time utilities', () {
    test('Formats time correctly', () {
      expect(DateTimeUtils.formatTime(timestamp), '10:30 AM');
    });

    test('Formats midnight and noon correctly', () {
      expect(DateTimeUtils.formatTime(DateTime(2026, 12, 1, 0, 5)), '12:05 AM');

      expect(
        DateTimeUtils.formatTime(DateTime(2026, 12, 1, 12, 5)),
        '12:05 PM',
      );
    });

    test('Formats yesterday across month boundaries', () {
      expect(
        DateTimeUtils.formatConversationTime(
          DateTime(2026, 11, 30, 23, 50),
          now: DateTime(2026, 12, 1, 10),
        ),
        'Yesterday',
      );
    });
  });

  // ==========================================
  // GROUP 2: UNREAD BADGE
  // ==========================================

  group('Unread badge', () {
    testWidgets('Displays unread message count', (tester) async {
      await launchWidget(tester, const UnreadBadge(count: 2));

      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('Hides badge when count is zero', (tester) async {
      await launchWidget(tester, const UnreadBadge(count: 0));

      expect(find.text('0'), findsNothing);
    });

    testWidgets('Displays 99+ for large counts', (tester) async {
      await launchWidget(tester, const UnreadBadge(count: 120));

      expect(find.text('99+'), findsOneWidget);
    });
  });

  // ==========================================
  // GROUP 3: CONVERSATION TILE
  // ==========================================

  group('Conversation tile', () {
    testWidgets('Displays contact and latest message', (tester) async {
      final conversation = ConversationModel(
        id: 'conv_001',
        participantOneId: 'user_001',
        participantTwoId: 'user_002',
        createdAt: timestamp,
        lastMessage: 'See you later!',
        lastMessageAt: timestamp,
        lastMessageSenderId: 'user_002',
        unreadCount: 2,
      );

      await launchWidget(
        tester,
        ConversationTile(
          conversation: conversation,
          contact: contact,
          currentUserId: 'user_001',
          onTap: () {},
        ),
      );

      expect(find.text('Aisyah Rahman'), findsOneWidget);

      expect(find.text('See you later!'), findsOneWidget);

      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('Displays outgoing message prefix', (tester) async {
      final conversation = ConversationModel(
        id: 'conv_001',
        participantOneId: 'user_001',
        participantTwoId: 'user_002',
        createdAt: timestamp,
        lastMessage: 'Hello!',
        lastMessageAt: timestamp,
        lastMessageSenderId: 'user_001',
      );

      await launchWidget(
        tester,
        ConversationTile(
          conversation: conversation,
          contact: contact,
          currentUserId: 'user_001',
          onTap: () {},
        ),
      );

      expect(find.text('You: Hello!'), findsOneWidget);
    });

    testWidgets('Responds to conversation tap', (tester) async {
      bool opened = false;

      final conversation = ConversationModel(
        id: 'conv_001',
        participantOneId: 'user_001',
        participantTwoId: 'user_002',
        createdAt: timestamp,
      );

      await launchWidget(
        tester,
        ConversationTile(
          conversation: conversation,
          contact: contact,
          currentUserId: 'user_001',

          onTap: () {
            opened = true;
          },
        ),
      );

      await tester.tap(find.text('Aisyah Rahman'));

      expect(opened, isTrue);
    });
  });

  // ==========================================
  // GROUP 4: MESSAGE BUBBLES
  // ==========================================

  group('Message bubble', () {
    testWidgets('Displays incoming message', (tester) async {
      final message = MessageModel(
        id: 'msg_001',
        conversationId: 'conv_001',
        senderId: 'user_002',
        recipientId: 'user_001',
        content: 'Good morning!',
        createdAt: timestamp,
        status: MessageStatus.delivered,
      );

      await launchWidget(
        tester,
        MessageBubble(message: message, currentUserId: 'user_001'),
      );

      expect(find.text('Good morning!'), findsOneWidget);

      expect(find.text('10:30 AM'), findsOneWidget);

      expect(find.byIcon(Icons.done_all), findsNothing);
    });

    testWidgets('Displays outgoing sent status', (tester) async {
      final message = MessageModel(
        id: 'msg_002',
        conversationId: 'conv_001',
        senderId: 'user_001',
        recipientId: 'user_002',
        content: 'Hello!',
        createdAt: timestamp,
        status: MessageStatus.sent,
      );

      await launchWidget(
        tester,
        MessageBubble(message: message, currentUserId: 'user_001'),
      );

      expect(find.text('Hello!'), findsOneWidget);

      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('Displays outgoing read status', (tester) async {
      final message = MessageModel(
        id: 'msg_003',
        conversationId: 'conv_001',
        senderId: 'user_001',
        recipientId: 'user_002',
        content: 'Test read status',
        createdAt: timestamp,
        status: MessageStatus.read,
      );

      await launchWidget(
        tester,
        MessageBubble(message: message, currentUserId: 'user_001'),
      );

      expect(find.byIcon(Icons.done_all), findsOneWidget);
    });
  });

  // ==========================================
  // GROUP 5: MESSAGE INPUT BAR
  // ==========================================

  group('Message input bar', () {
    final sendButton = find.byKey(const Key('send_message_button'));

    testWidgets('Disables send button for empty input', (tester) async {
      await launchWidget(tester, MessageInputBar(onSend: (_) => true));

      final button = tester.widget<IconButton>(sendButton);

      expect(button.onPressed, isNull);
    });

    testWidgets('Rejects whitespace-only input', (tester) async {
      await launchWidget(tester, MessageInputBar(onSend: (_) => true));

      await tester.enterText(find.byType(TextField), '   ');

      await tester.pump();

      final button = tester.widget<IconButton>(sendButton);

      expect(button.onPressed, isNull);
    });

    testWidgets('Sends message and clears accepted input', (tester) async {
      String? sentMessage;

      await launchWidget(
        tester,
        MessageInputBar(
          onSend: (message) {
            sentMessage = message;
            return true;
          },
        ),
      );

      await tester.enterText(
        find.byType(TextField),
        '  Hello from the prototype!  ',
      );

      await tester.pump();

      await tester.tap(sendButton);
      await tester.pumpAndSettle();

      expect(sentMessage, 'Hello from the prototype!');

      final field = tester.widget<TextField>(find.byType(TextField));

      expect(field.controller!.text, isEmpty);
    });

    testWidgets('Preserves input when sending fails', (tester) async {
      await launchWidget(tester, MessageInputBar(onSend: (_) => false));

      await tester.enterText(find.byType(TextField), 'Retry this message');

      await tester.pump();

      await tester.tap(sendButton);
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));

      expect(field.controller!.text, 'Retry this message');
    });
  });

  // ==========================================
  // GROUP 6: CHAT HEADER
  // ==========================================

  group('Chat header', () {
    testWidgets('Displays contact name and online presence', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: ChatHeader(contact: contact, onCallPressed: () {}),
          ),
        ),
      );

      expect(find.text('Aisyah Rahman'), findsOneWidget);

      expect(find.text('Online'), findsOneWidget);
    });

    testWidgets('Call button invokes callback', (tester) async {
      bool callPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: ChatHeader(
              contact: contact,

              onCallPressed: () {
                callPressed = true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('chat_call_button')));

      await tester.pump();

      expect(callPressed, isTrue);
    });
  });
}
