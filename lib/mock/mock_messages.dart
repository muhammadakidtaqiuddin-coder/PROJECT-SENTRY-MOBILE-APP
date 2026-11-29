import '../models/message_model.dart';

class MockMessages {
  MockMessages._();

  static List<MessageModel> generate() {
    final now = DateTime.now();

    return [
      MessageModel(
        id: 'msg_001',
        conversationId: 'conv_001',
        senderId: 'user_002',
        recipientId: 'user_001',
        content: 'Hi! How is your project going?',
        createdAt: now.subtract(const Duration(minutes: 30)),
        status: MessageStatus.read,
      ),

      MessageModel(
        id: 'msg_002',
        conversationId: 'conv_001',
        senderId: 'user_001',
        recipientId: 'user_002',
        content: 'Going well! I am working on the app.',
        createdAt: now.subtract(const Duration(minutes: 28)),
        status: MessageStatus.read,
      ),

      MessageModel(
        id: 'msg_003',
        conversationId: 'conv_001',
        senderId: 'user_002',
        recipientId: 'user_001',
        content: 'That sounds great!',
        createdAt: now.subtract(const Duration(minutes: 26)),
        status: MessageStatus.delivered,
      ),

      MessageModel(
        id: 'msg_004',
        conversationId: 'conv_001',
        senderId: 'user_002',
        recipientId: 'user_001',
        content: 'See you later!',
        createdAt: now.subtract(const Duration(minutes: 25)),
        status: MessageStatus.delivered,
      ),

      MessageModel(
        id: 'msg_005',
        conversationId: 'conv_002',
        senderId: 'user_001',
        recipientId: 'user_003',
        content: 'I have sent you the project update.',
        createdAt: now.subtract(const Duration(hours: 1)),
        status: MessageStatus.read,
      ),

      MessageModel(
        id: 'msg_006',
        conversationId: 'conv_002',
        senderId: 'user_003',
        recipientId: 'user_001',
        content: 'Thanks for the update.',
        createdAt: now.subtract(const Duration(minutes: 55)),
        status: MessageStatus.read,
      ),

      MessageModel(
        id: 'msg_007',
        conversationId: 'conv_003',
        senderId: 'user_004',
        recipientId: 'user_001',
        content: 'Are you free tomorrow?',
        createdAt: now.subtract(const Duration(hours: 20)),
        status: MessageStatus.delivered,
      ),

      MessageModel(
        id: 'msg_008',
        conversationId: 'conv_004',
        senderId: 'user_005',
        recipientId: 'user_001',
        content: 'I have received the document.',
        createdAt: now.subtract(const Duration(days: 1)),
        status: MessageStatus.read,
      ),
    ];
  }
}
