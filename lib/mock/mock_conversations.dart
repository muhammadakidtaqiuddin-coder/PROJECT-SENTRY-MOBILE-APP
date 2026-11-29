
import '../models/conversation_model.dart';
import '../models/message_model.dart';

class MockConversations {
  MockConversations._();

  static List<ConversationModel> generate(
    List<MessageModel> messages,
  ) {
    final now = DateTime.now();

    final definitions = <String, String>{
      'conv_001': 'user_002',
      'conv_002': 'user_003',
      'conv_003': 'user_004',
      'conv_004': 'user_005',
    };

    return definitions.entries.map((entry) {
      final conversationMessages = messages
          .where(
            (message) =>
                message.conversationId == entry.key,
          )
          .toList()
        ..sort(
          (a, b) =>
              a.createdAt.compareTo(b.createdAt),
        );

      final lastMessage =
          conversationMessages.isNotEmpty
              ? conversationMessages.last
              : null;

      final unreadCount = conversationMessages.where(
        (message) =>
            message.recipientId == 'user_001' &&
            message.status != MessageStatus.read,
      ).length;

      return ConversationModel(
        id: entry.key,
        participantOneId: 'user_001',
        participantTwoId: entry.value,
        createdAt: conversationMessages.isNotEmpty
            ? conversationMessages.first.createdAt
            : now,
        lastMessage: lastMessage?.content,
        lastMessageAt: lastMessage?.createdAt,
        lastMessageSenderId: lastMessage?.senderId,
        unreadCount: unreadCount,
      );
    }).toList();
  }
}
