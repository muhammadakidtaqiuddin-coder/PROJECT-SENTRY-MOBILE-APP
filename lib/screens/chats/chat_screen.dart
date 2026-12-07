import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_time_utils.dart';

import '../../models/message_model.dart';
import '../../models/user_model.dart';

import '../../providers/messaging_controller.dart';
import '../../providers/security_controller.dart';

import '../../widgets/chats/chat_header.dart';
import '../../widgets/chats/message_bubble.dart';
import '../../widgets/chats/message_input_bar.dart';

import '../../widgets/security/security_warning_banner.dart';

import '../security/risk_details_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.controller,
    required this.securityController,
    required this.conversationId,
  });

  final MessagingController controller;
  final SecurityController securityController;
  final String conversationId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _scrollController = ScrollController();

  // ==========================================
  // RISK DETAILS
  // ==========================================

  void _openRiskDetails({
    required String contactId,
    required String contactName,
  }) {
    final assessment = widget.securityController.getAssessment(contactId);

    if (assessment == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Risk assessment is unavailable.')),
      );

      return;
    }

    FocusScope.of(context).unfocus();

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            RiskDetailsScreen(contactName: contactName, assessment: assessment),
      ),
    );
  }

  // ==========================================
  // LOCAL MESSAGE SENDING
  // ==========================================

  bool _sendMessage(String content) {
    final accepted = widget.controller.sendMessage(
      conversationId: widget.conversationId,
      content: content,
    );

    if (accepted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) {
          return;
        }

        _scrollController.animateTo(
          0,
          duration: AppConstants.animationNormal,
          curve: Curves.easeOut,
        );
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Message could not be sent. '
            'Please try again.',
          ),
        ),
      );
    }

    return accepted;
  }

  // ==========================================
  // CALL VERIFICATION DIALOG
  // ==========================================

  Future<void> _showVerificationDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.verified_user_outlined, size: 42),

          title: const Text('Verify sender identity'),

          content: const SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'If you are uncertain about the identity '
                  'of this sender, verify them through '
                  'an independent communication channel.',
                ),

                SizedBox(height: AppConstants.spacingMd),

                Text(
                  'Use a phone number you already know '
                  'and trust. Do not rely solely on '
                  'contact details provided in a message.',
                ),

                SizedBox(height: AppConstants.spacingMd),

                Text(
                  'Prototype mode: no real phone call '
                  'will be placed.',
                ),
              ],
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // SECURITY WARNING
  // ==========================================

  Widget _buildSecurityWarning(UserModel contact) {
    return ListenableBuilder(
      listenable: widget.securityController,
      builder: (context, child) {
        final assessment = widget.securityController.getAssessment(contact.id);

        return SecurityWarningBanner(
          assessment: assessment,

          onViewDetails: () {
            _openRiskDetails(
              contactId: contact.id,
              contactName: contact.displayName,
            );
          },
        );
      },
    );
  }

  // ==========================================
  // DATE SEPARATOR
  // ==========================================

  Widget _buildDateSeparator(BuildContext context, DateTime timestamp) {
    final theme = Theme.of(context);

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: AppConstants.spacingMd),

        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingMd,
          vertical: AppConstants.spacingXs,
        ),

        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,

          borderRadius: BorderRadius.circular(20),
        ),

        child: Text(
          DateTimeUtils.formatDateSeparator(timestamp),
          style: theme.textTheme.bodySmall,
        ),
      ),
    );
  }

  // ==========================================
  // EMPTY MESSAGE STATE
  // ==========================================

  Widget _buildEmptyMessages(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 64,
              color: theme.colorScheme.primary,
            ),

            const SizedBox(height: AppConstants.spacingMd),

            Text(
              'Start a conversation',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: AppConstants.spacingSm),

            const Text(
              'Send your first message below.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MESSAGE HISTORY
  // ==========================================

  Widget _buildMessageList(List<MessageModel> messages) {
    if (messages.isEmpty) {
      return _buildEmptyMessages(context);
    }

    return ListView.builder(
      key: const Key('chat_message_list'),

      controller: _scrollController,

      reverse: true,

      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,

      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.spacingMd,
        vertical: AppConstants.spacingSm,
      ),

      itemCount: messages.length,

      itemBuilder: (context, index) {
        final messageIndex = messages.length - 1 - index;

        final message = messages[messageIndex];

        final previousMessage = messageIndex > 0
            ? messages[messageIndex - 1]
            : null;

        final showDateSeparator =
            previousMessage == null ||
            !DateTimeUtils.isSameDay(
              message.createdAt.toLocal(),
              previousMessage.createdAt.toLocal(),
            );

        return Column(
          key: ValueKey(message.id),
          children: [
            if (showDateSeparator)
              _buildDateSeparator(context, message.createdAt),

            MessageBubble(
              message: message,
              currentUserId: widget.controller.currentUser.id,
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // CONTROLLER LIFECYCLE
  // ==========================================

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final conversation = widget.controller.getConversationById(
      widget.conversationId,
    );

    final contact = conversation == null
        ? null
        : widget.controller.getConversationContact(conversation);

    if (conversation == null || contact == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Conversation')),
        body: const Center(child: Text('Conversation unavailable.')),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: true,

      appBar: ChatHeader(
        contact: contact,
        onCallPressed: _showVerificationDialog,
      ),

      body: SafeArea(
        top: false,
        bottom: false,

        child: LayoutBuilder(
          builder: (context, constraints) {
            return Column(
              children: [
                // Limit the warning height so that
                // the message area remains usable.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * 0.45,
                  ),

                  child: SingleChildScrollView(
                    key: const Key('security_warning_scroll'),

                    child: _buildSecurityWarning(contact),
                  ),
                ),

                Expanded(
                  child: ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, child) {
                      final messages = widget.controller.messagesFor(
                        widget.conversationId,
                      );

                      return _buildMessageList(messages);
                    },
                  ),
                ),

                MessageInputBar(onSend: _sendMessage),
              ],
            );
          },
        ),
      ),
    );
  }
}
