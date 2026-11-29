enum MessageStatus { sending, sent, delivered, read, failed }

class MessageModel {
  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.recipientId,
    required this.content,
    required this.createdAt,
    this.status = MessageStatus.sent,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String recipientId;
  final String content;
  final DateTime createdAt;
  final MessageStatus status;

  bool isOutgoing(String currentUserId) {
    return senderId == currentUserId;
  }

  MessageModel copyWith({MessageStatus? status}) {
    return MessageModel(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      recipientId: recipientId,
      content: content,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }
}
