import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_time_utils.dart';

import '../../models/message_model.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.currentUserId,
  });

  final MessageModel message;
  final String currentUserId;

  Widget _buildStatusIcon(Color color) {
    switch (message.status) {
      case MessageStatus.sending:
        return Icon(
          Icons.access_time,
          size: 15,
          color: color,
          semanticLabel: 'Sending',
        );

      case MessageStatus.sent:
        return Icon(Icons.check, size: 15, color: color, semanticLabel: 'Sent');

      case MessageStatus.delivered:
        return Icon(
          Icons.done_all,
          size: 15,
          color: color,
          semanticLabel: 'Delivered',
        );

      case MessageStatus.read:
        return const Icon(
          Icons.done_all,
          size: 15,
          color: Color(0xFFBAE6FD),
          semanticLabel: 'Read',
        );

      case MessageStatus.failed:
        return const Icon(
          Icons.error_outline,
          size: 15,
          color: Color(0xFFFECACA),
          semanticLabel: 'Failed to send',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final isOutgoing = message.isOutgoing(currentUserId);

    final isDark = theme.brightness == Brightness.dark;

    final bubbleColor = isOutgoing
        ? AppColors.outgoingBubble
        : isDark
        ? AppColors.darkIncomingBubble
        : AppColors.incomingBubble;

    final textColor = isOutgoing
        ? AppColors.outgoingBubbleText
        : theme.colorScheme.onSurface;

    final timestampColor = isOutgoing
        ? const Color(0xFFEDE9FE)
        : theme.colorScheme.onSurfaceVariant;

    return Align(
      alignment: isOutgoing ? Alignment.centerRight : Alignment.centerLeft,

      child: LayoutBuilder(
        builder: (context, constraints) {
          return Container(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.80),

            margin: const EdgeInsets.symmetric(vertical: 4),

            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.spacingMd,
              vertical: AppConstants.spacingSm,
            ),

            decoration: BoxDecoration(
              color: bubbleColor,

              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),

                bottomLeft: Radius.circular(isOutgoing ? 16 : 4),

                bottomRight: Radius.circular(isOutgoing ? 4 : 16),
              ),
            ),

            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  message.content,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: textColor,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 4),

                Row(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Text(
                      DateTimeUtils.formatTime(message.createdAt),

                      style: theme.textTheme.bodySmall?.copyWith(
                        color: timestampColor,
                        fontSize: 10,
                      ),
                    ),

                    if (isOutgoing) ...[
                      const SizedBox(width: 4),

                      _buildStatusIcon(timestampColor),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
