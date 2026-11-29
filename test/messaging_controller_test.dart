import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/message_model.dart';

import 'package:project_sentry_mobile_app/providers/messaging_controller.dart';

void main() {
  late MessagingController controller;

  setUp(() {
    controller = MessagingController();
  });

  tearDown(() {
    controller.dispose();
  });

  group('Messaging controller', () {
    test('Loads current mock user', () {
      expect(controller.currentUser.id, 'user_001');

      expect(controller.currentUser.email, 'demo@example.com');
    });

    test('Loads five individual contacts', () {
      expect(controller.contacts.length, 5);
    });

    test('Loads four mock conversations', () {
      expect(controller.conversations.length, 4);
    });

    test('Searches contacts by name', () {
      final results = controller.searchContacts('aisyah');

      expect(results.length, 1);

      expect(results.first.displayName, 'Aisyah Rahman');
    });

    test('Searches conversations by contact name', () {
      final results = controller.searchConversations('daniel');

      expect(results.length, 1);

      expect(results.first.id, 'conv_002');
    });

    test('Existing conversation is reused', () {
      final conversation = controller.startConversation('user_002');

      expect(conversation.id, 'conv_001');

      expect(controller.conversations.length, 4);
    });

    test('Creates a new individual conversation', () {
      final conversation = controller.startConversation('user_006');

      expect(conversation.containsUser('user_001'), isTrue);

      expect(conversation.containsUser('user_006'), isTrue);

      expect(controller.conversations.length, 5);
    });

    test('Cannot create a conversation with self', () {
      expect(
        () => controller.startConversation(controller.currentUser.id),
        throwsArgumentError,
      );
    });

    test('Rejects nonexistent contacts', () {
      expect(
        () => controller.startConversation('unknown_user'),
        throwsArgumentError,
      );
    });

    test('Sends a local text message', () {
      final previousCount = controller.messagesFor('conv_001').length;

      final result = controller.sendMessage(
        conversationId: 'conv_001',
        content: 'Hello from the prototype!',
      );

      expect(result, isTrue);

      final messages = controller.messagesFor('conv_001');

      expect(messages.length, previousCount + 1);

      expect(messages.last.content, 'Hello from the prototype!');

      expect(messages.last.senderId, controller.currentUser.id);

      expect(messages.last.status, MessageStatus.sent);
    });

    test('Rejects empty messages', () {
      final previousCount = controller.messagesFor('conv_001').length;

      final result = controller.sendMessage(
        conversationId: 'conv_001',
        content: '   ',
      );

      expect(result, isFalse);

      expect(controller.messagesFor('conv_001').length, previousCount);
    });

    test('Rejects unknown conversation IDs', () {
      final result = controller.sendMessage(
        conversationId: 'unknown_conversation',
        content: 'Test message',
      );

      expect(result, isFalse);
    });

    test('Updates last message preview', () {
      controller.sendMessage(
        conversationId: 'conv_001',
        content: 'Updated preview',
      );

      final conversation = controller.getConversationById('conv_001');

      expect(conversation?.lastMessage, 'Updated preview');
    });

    test('Recently active conversation appears first', () {
      controller.sendMessage(
        conversationId: 'conv_004',
        content: 'New activity',
      );

      expect(controller.conversations.first.id, 'conv_004');
    });

    test('Marks conversation as read', () {
      expect(controller.getConversationById('conv_001')?.unreadCount, 2);

      controller.markConversationAsRead('conv_001');

      expect(controller.getConversationById('conv_001')?.unreadCount, 0);

      final incomingMessages = controller
          .messagesFor('conv_001')
          .where((message) => message.recipientId == controller.currentUser.id);

      expect(
        incomingMessages.every(
          (message) => message.status == MessageStatus.read,
        ),
        isTrue,
      );
    });

    test('Updates total unread count', () {
      expect(controller.totalUnreadCount, 3);

      controller.markConversationAsRead('conv_001');

      expect(controller.totalUnreadCount, 1);
    });

    test('Notifies listeners after sending a message', () {
      int notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      controller.sendMessage(
        conversationId: 'conv_001',
        content: 'State update test',
      );

      expect(notifications, 1);
    });
  });
}
