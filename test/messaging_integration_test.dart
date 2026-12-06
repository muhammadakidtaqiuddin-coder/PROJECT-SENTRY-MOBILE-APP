import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/navigation/app_routes.dart';
import 'package:project_sentry_mobile_app/navigation/main_navigation.dart';

import 'package:project_sentry_mobile_app/screens/chats/chat_screen.dart';

import 'package:project_sentry_mobile_app/widgets/chats/conversation_tile.dart';
import 'package:project_sentry_mobile_app/widgets/chats/message_bubble.dart';
import 'package:project_sentry_mobile_app/widgets/chats/message_input_bar.dart';
import 'package:project_sentry_mobile_app/widgets/chats/unread_badge.dart';

Future<void> launchMessagingApp(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(home: const MainNavigation(), routes: AppRoutes.routes),
  );

  await tester.pumpAndSettle();
}

Finder navigationDestination(String label) {
  return find.descendant(
    of: find.byType(NavigationBar),

    matching: find.text(label),
  );
}

Future<void> openAisyahConversation(WidgetTester tester) async {
  final conversation = find.byKey(const ValueKey('conv_001'));

  await tester.ensureVisible(conversation);

  await tester.tap(conversation);

  await tester.pumpAndSettle();
}

Future<void> sendLocalMessage(WidgetTester tester, String message) async {
  final composer = find.descendant(
    of: find.byType(MessageInputBar),

    matching: find.byType(TextField),
  );

  await tester.enterText(composer, message);

  await tester.pump();

  await tester.tap(find.byKey(const Key('send_message_button')));

  await tester.pumpAndSettle();
}

Future<void> returnToConversationList(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));

  await tester.pumpAndSettle();
}

void main() {
  group('Messaging integration', () {
    // TEST 01
    testWidgets('Displays existing mock conversations', (tester) async {
      await launchMessagingApp(tester);

      expect(find.byType(ConversationTile), findsNWidgets(4));

      expect(find.text('Aisyah Rahman'), findsOneWidget);

      expect(find.text('See you later!'), findsOneWidget);
    });

    // TEST 02
    testWidgets('Search filters conversation list', (tester) async {
      await launchMessagingApp(tester);

      await tester.enterText(
        find.byKey(const Key('chat_search_field')),

        'Daniel',
      );

      await tester.pumpAndSettle();

      expect(find.text('Daniel Lee'), findsOneWidget);

      expect(find.text('Aisyah Rahman'), findsNothing);

      expect(find.byType(ConversationTile), findsOneWidget);
    });

    // TEST 03
    testWidgets('Displays empty conversation search state', (tester) async {
      await launchMessagingApp(tester);

      await tester.enterText(
        find.byKey(const Key('chat_search_field')),

        'nonexistent contact',
      );

      await tester.pumpAndSettle();

      expect(find.text('No matching conversations'), findsOneWidget);

      expect(find.byType(ConversationTile), findsNothing);
    });

    // TEST 04
    testWidgets('Opening conversation displays message history', (
      tester,
    ) async {
      await launchMessagingApp(tester);

      await openAisyahConversation(tester);

      expect(find.byType(ChatScreen), findsOneWidget);

      expect(find.byType(MessageBubble), findsNWidgets(4));

      expect(find.text('See you later!'), findsOneWidget);

      expect(find.byType(MessageInputBar), findsOneWidget);
    });

    // TEST 05
    testWidgets('Sending a local message updates conversation', (tester) async {
      await launchMessagingApp(tester);

      await openAisyahConversation(tester);

      await sendLocalMessage(tester, 'Integration test message');

      expect(find.text('Integration test message'), findsOneWidget);

      final composer = tester.widget<TextField>(
        find.descendant(
          of: find.byType(MessageInputBar),

          matching: find.byType(TextField),
        ),
      );

      expect(composer.controller!.text, isEmpty);
    });

    // TEST 06
    testWidgets('Sent message updates chat preview', (tester) async {
      await launchMessagingApp(tester);

      await openAisyahConversation(tester);

      await sendLocalMessage(tester, 'Updated chat preview');

      await returnToConversationList(tester);

      expect(find.text('You: Updated chat preview'), findsOneWidget);
    });

    // TEST 07
    testWidgets('Opening conversation clears its unread badge', (tester) async {
      await launchMessagingApp(tester);

      final conversation = find.byKey(const ValueKey('conv_001'));

      expect(
        find.descendant(of: conversation, matching: find.byType(UnreadBadge)),
        findsOneWidget,
      );

      await openAisyahConversation(tester);

      await returnToConversationList(tester);

      expect(
        find.descendant(of: conversation, matching: find.byType(UnreadBadge)),
        findsNothing,
      );
    });

    // TEST 08
    testWidgets('Searches contacts by email', (tester) async {
      await launchMessagingApp(tester);

      await tester.tap(navigationDestination('Contacts'));

      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('contact_search_field')),

        'sarah@example.com',
      );

      await tester.pumpAndSettle();

      expect(find.text('Sarah Lim'), findsOneWidget);

      expect(find.text('Daniel Lee'), findsNothing);

      expect(find.text('1 contacts'), findsOneWidget);
    });

    // TEST 09

    // TEST 09
    testWidgets('Creates new individual conversation', (tester) async {
      await launchMessagingApp(tester);

      await tester.tap(find.byKey(const Key('new_conversation_fab')));

      await tester.pumpAndSettle();

      // Verify that Contacts has opened.
      expect(find.text('5 contacts'), findsOneWidget);

      final sarah = find.byKey(const ValueKey('contact_user_006'));

      // Scroll until Sarah's contact tile is built.
      await tester.scrollUntilVisible(
        sarah,
        150,
        scrollable: find.descendant(
          of: find.byKey(const PageStorageKey('contact_list')),
          matching: find.byType(Scrollable),
        ),
      );

      await tester.pumpAndSettle();

      expect(sarah, findsOneWidget);

      await tester.tap(sarah);

      await tester.pumpAndSettle();

      expect(find.byType(ChatScreen), findsOneWidget);

      expect(find.text('Sarah Lim'), findsOneWidget);

      expect(find.text('Start a conversation'), findsOneWidget);

      await sendLocalMessage(tester, 'Hello Sarah!');

      await returnToConversationList(tester);

      expect(find.text('You: Hello Sarah!'), findsOneWidget);
    });

    // TEST 10
    testWidgets('Call button opens verification guidance', (tester) async {
      await launchMessagingApp(tester);

      await openAisyahConversation(tester);

      await tester.tap(find.byKey(const Key('chat_call_button')));

      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);

      expect(find.text('Verify sender identity'), findsOneWidget);

      expect(
        find.text(
          'Prototype mode: no real phone call '
          'will be placed.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Close'));

      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);

      expect(find.byType(ChatScreen), findsOneWidget);
    });
  });
}
