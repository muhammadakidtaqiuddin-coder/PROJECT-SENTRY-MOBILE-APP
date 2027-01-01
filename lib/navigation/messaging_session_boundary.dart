import 'package:flutter/widgets.dart';

import '../models/conversation.dart';
import '../providers/auth_controller.dart';
import '../providers/conversation_controller.dart';
import '../providers/message_controller.dart';
import '../providers/messaging_scope.dart';
import '../services/conversation_service.dart';
import '../services/message_service.dart';

/// Owns the reactive controllers, but borrows the service instances.
/// Place above the authentication-keyed navigation tree so it survives
/// route resets and can invalidate account-specific data synchronously.
class MessagingSessionBoundary extends StatefulWidget {
  const MessagingSessionBoundary({
    super.key,
    required this.authController,
    required this.conversationService,
    required this.messageService,
    required this.child,
  });

  final AuthController authController;
  final ConversationService conversationService;
  final MessageService messageService;
  final Widget child;

  @override
  State<MessagingSessionBoundary> createState() =>
      _MessagingSessionBoundaryState();
}

class _MessagingSessionBoundaryState extends State<MessagingSessionBoundary> {
  late ConversationController _conversations;
  late MessageController _messages;
  String? _sessionUid;
  bool _disposed = false;

  void _createControllers() {
    _conversations = ConversationController(widget.conversationService);
    _messages = MessageController(widget.messageService);
  }

  @override
  void initState() {
    super.initState();
    _createControllers();
    widget.authController.addListener(_synchroniseSession);
    _synchroniseSession();
  }

  void _synchroniseSession() {
    if (_disposed) return;

    final auth = widget.authController;
    final candidate = auth.isAuthenticated ? auth.currentUser?.uid : null;
    final uid =
        candidate != null && Conversation.isValidParticipantUid(candidate)
        ? candidate
        : null;

    // Auth operation/loading notifications do not create new sessions.
    // A null event followed by the same UID is a new session.
    if (_sessionUid == uid) return;
    _sessionUid = uid;

    // Clear both old views before starting observation for another account.
    _messages.activateSession(null);
    _conversations.activateSession(null);
    if (uid != null) {
      _messages.activateSession(uid);
      _conversations.activateSession(uid);
    }
  }

  @override
  void didUpdateWidget(covariant MessagingSessionBoundary oldWidget) {
    super.didUpdateWidget(oldWidget);
    final authChanged = !identical(
      oldWidget.authController,
      widget.authController,
    );
    final servicesChanged =
        !identical(oldWidget.conversationService, widget.conversationService) ||
        !identical(oldWidget.messageService, widget.messageService);
    if (!authChanged && !servicesChanged) return;

    oldWidget.authController.removeListener(_synchroniseSession);
    _messages.dispose();
    _conversations.dispose();
    _sessionUid = null;
    _createControllers();
    widget.authController.addListener(_synchroniseSession);
    _synchroniseSession();
  }

  @override
  void dispose() {
    _disposed = true;
    widget.authController.removeListener(_synchroniseSession);
    _messages.dispose();
    _conversations.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MessagingScope(
    conversations: _conversations,
    messages: _messages,
    child: widget.child,
  );
}
