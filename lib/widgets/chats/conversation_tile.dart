import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_time_utils.dart';

import '../../models/conversation_model.dart';
import '../../models/user_model.dart';
import '../../models/risk_level.dart';

import '../common/profile_avatar.dart';
import '../security/risk_status_indicator.dart';

import 'unread_badge.dart';

class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.contact,
    required this.currentUserId,
    required this.onTap,
    this.riskLevel,
  });

  final ConversationModel conversation;
  final UserModel contact;
  final String currentUserId;
  final VoidCallback onTap;
  final RiskLevel? riskLevel;

  String get _messagePreview {
    final message = conversation.lastMessage;

    if (message == null || message.trim().isEmpty) {
      return 'Start a conversation';
    }

    if (conversation.lastMessageSenderId == currentUserId) {
      return 'You: $message';
    }

    return message;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final hasUnread = conversation.unreadCount > 0;

    final hasWarning = riskLevel?.requiresWarning ?? false;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingMd,
          vertical: AppConstants.spacingMd,
        ),
        child: Row(
          children: [
            ProfileAvatar(
              name: contact.displayName,
              imageUrl: contact.avatarUrl,
              size: AppConstants.avatarMd,
              status: contact.isOnline
                  ? AvatarStatus.online
                  : AvatarStatus.offline,
            ),

            const SizedBox(width: AppConstants.spacingMd),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),

                  if (hasWarning) ...[
                    const SizedBox(height: AppConstants.spacingXs),

                    RiskStatusIndicator(level: riskLevel),
                  ],

                  const SizedBox(height: AppConstants.spacingXs),

                  Text(
                    _messagePreview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: hasUnread
                          ? FontWeight.w500
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: AppConstants.spacingSm),

            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  DateTimeUtils.formatConversationTime(
                    conversation.lastMessageAt,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: hasUnread
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                    fontWeight: hasUnread ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),

                if (hasUnread) ...[
                  const SizedBox(height: AppConstants.spacingSm),

                  UnreadBadge(count: conversation.unreadCount),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
