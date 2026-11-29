import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../models/message_model.dart';
import '../models/conversation_model.dart';

import '../mock/mock_users.dart';
import '../mock/mock_messages.dart';
import '../mock/mock_conversations.dart';

class MessagingController extends ChangeNotifier {
  MessagingController() {
    _messages.addAll(MockMessages.generate());

    _conversations.addAll(MockConversations.generate(_messages));
  }

  final UserModel currentUser = MockUsers.currentUser;

  final List<UserModel> _contacts = [...MockUsers.contacts];

  final List<ConversationModel> _conversations = [];

  final List<MessageModel> _messages = [];

  int _messageSequence = 0;

  // --------------------------------------------------
  // CONTACTS
  // --------------------------------------------------

  List<UserModel> get contacts {
    final result = [..._contacts];

    result.sort(
      (a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
    );

    return List.unmodifiable(result);
  }

  UserModel? getUserById(String userId) {
    if (userId == currentUser.id) {
      return currentUser;
    }

    for (final user in _contacts) {
      if (user.id == userId) {
        return user;
      }
    }

    return null;
  }

  List<UserModel> searchContacts(String query) {
    final normalized = query.trim().toLowerCase();

    if (normalized.isEmpty) {
      return contacts;
    }

    return contacts.where((user) {
      return user.displayName.toLowerCase().contains(normalized) ||
          user.email.toLowerCase().contains(normalized) ||
          (user.phoneNumber ?? '').contains(normalized);
    }).toList();
  }

  // --------------------------------------------------
  // CONVERSATIONS
  // --------------------------------------------------

  List<ConversationModel> get conversations {
    final result = [..._conversations];

    result.sort((a, b) {
      final aTime = a.lastMessageAt ?? a.createdAt;
      final bTime = b.lastMessageAt ?? b.createdAt;

      return bTime.compareTo(aTime);
    });

    return List.unmodifiable(result);
  }

  ConversationModel? getConversationById(String conversationId) {
    for (final conversation in _conversations) {
      if (conversation.id == conversationId) {
        return conversation;
      }
    }

    return null;
  }

  UserModel? getConversationContact(ConversationModel conversation) {
    final contactId = conversation.otherParticipantId(currentUser.id);

    return getUserById(contactId);
  }

  List<ConversationModel> searchConversations(String query) {
    final normalized = query.trim().toLowerCase();

    if (normalized.isEmpty) {
      return conversations;
    }

    return conversations.where((conversation) {
      final contact = getConversationContact(conversation);

      final name = contact?.displayName.toLowerCase() ?? '';

      final lastMessage = conversation.lastMessage?.toLowerCase() ?? '';

      return name.contains(normalized) || lastMessage.contains(normalized);
    }).toList();
  }

  ConversationModel startConversation(String contactId) {
    if (contactId == currentUser.id) {
      throw ArgumentError('You cannot start a conversation with yourself.');
    }

    if (getUserById(contactId) == null) {
      throw ArgumentError('Contact does not exist.');
    }

    // Reuse an existing individual conversation.
    for (final conversation in _conversations) {
      if (conversation.containsUser(currentUser.id) &&
          conversation.containsUser(contactId)) {
        return conversation;
      }
    }

    final participantIds = [currentUser.id, contactId]..sort();

    final conversation = ConversationModel(
      id: 'conv_${participantIds.join('_')}',
      participantOneId: participantIds[0],
      participantTwoId: participantIds[1],
      createdAt: DateTime.now(),
    );

    _conversations.add(conversation);

    notifyListeners();

    return conversation;
  }

  // --------------------------------------------------
  // MESSAGES
  // --------------------------------------------------

  List<MessageModel> messagesFor(String conversationId) {
    final result = _messages
        .where((message) => message.conversationId == conversationId)
        .toList();

    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    return List.unmodifiable(result);
  }

  bool sendMessage({required String conversationId, required String content}) {
    final normalized = content.trim();

    if (normalized.isEmpty) {
      return false;
    }

    final index = _conversations.indexWhere(
      (conversation) => conversation.id == conversationId,
    );

    if (index == -1) {
      return false;
    }

    final conversation = _conversations[index];

    if (!conversation.containsUser(currentUser.id)) {
      return false;
    }

    final recipientId = conversation.otherParticipantId(currentUser.id);

    final now = DateTime.now();

    _messageSequence++;

    final message = MessageModel(
      id:
          'local_${now.microsecondsSinceEpoch}'
          '_$_messageSequence',
      conversationId: conversationId,
      senderId: currentUser.id,
      recipientId: recipientId,
      content: normalized,
      createdAt: now,
      status: MessageStatus.sent,
    );

    _messages.add(message);

    _conversations[index] = conversation.copyWith(
      lastMessage: message.content,
      lastMessageAt: message.createdAt,
      lastMessageSenderId: message.senderId,
    );

    notifyListeners();

    return true;
  }

  // --------------------------------------------------
  // UNREAD MESSAGES
  // --------------------------------------------------

  int get totalUnreadCount {
    return _conversations.fold<int>(
      0,
      (total, conversation) => total + conversation.unreadCount,
    );
  }

  void markConversationAsRead(String conversationId) {
    final index = _conversations.indexWhere(
      (conversation) => conversation.id == conversationId,
    );

    if (index == -1) {
      return;
    }

    final conversation = _conversations[index];

    bool changed = conversation.unreadCount > 0;

    for (int i = 0; i < _messages.length; i++) {
      final message = _messages[i];

      if (message.conversationId == conversationId &&
          message.recipientId == currentUser.id &&
          message.status != MessageStatus.read) {
        _messages[i] = message.copyWith(status: MessageStatus.read);

        changed = true;
      }
    }

    if (!changed) {
      return;
    }

    _conversations[index] = conversation.copyWith(unreadCount: 0);

    notifyListeners();
  }
}
