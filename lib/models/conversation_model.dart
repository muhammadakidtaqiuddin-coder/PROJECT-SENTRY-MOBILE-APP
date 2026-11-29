class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.participantOneId,
    required this.participantTwoId,
    required this.createdAt,
    this.lastMessage,
    this.lastMessageAt,
    this.lastMessageSenderId,
    this.unreadCount = 0,
  }) : assert(participantOneId != participantTwoId),
       assert(unreadCount >= 0);

  final String id;

  final String participantOneId;
  final String participantTwoId;

  final DateTime createdAt;

  final String? lastMessage;
  final DateTime? lastMessageAt;
  final String? lastMessageSenderId;

  final int unreadCount;

  bool containsUser(String userId) {
    return participantOneId == userId || participantTwoId == userId;
  }

  String otherParticipantId(String currentUserId) {
    if (participantOneId == currentUserId) {
      return participantTwoId;
    }

    if (participantTwoId == currentUserId) {
      return participantOneId;
    }

    throw ArgumentError('The user is not a participant in this conversation.');
  }

  ConversationModel copyWith({
    String? lastMessage,
    DateTime? lastMessageAt,
    String? lastMessageSenderId,
    int? unreadCount,
  }) {
    return ConversationModel(
      id: id,
      participantOneId: participantOneId,
      participantTwoId: participantTwoId,
      createdAt: createdAt,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}
