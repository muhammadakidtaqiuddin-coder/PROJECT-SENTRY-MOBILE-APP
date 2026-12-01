import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_time_utils.dart';

import '../../models/user_model.dart';

import '../common/profile_avatar.dart';

class ChatHeader extends StatelessWidget implements PreferredSizeWidget {
  const ChatHeader({
    super.key,
    required this.contact,
    required this.onCallPressed,
    this.onBackPressed,
  });

  final UserModel contact;

  final VoidCallback onCallPressed;

  final VoidCallback? onBackPressed;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final presence = contact.isOnline
        ? 'Online'
        : DateTimeUtils.formatLastSeen(contact.lastSeen);

    return AppBar(
      toolbarHeight: 64,

      leading: BackButton(
        onPressed:
            onBackPressed ??
            () {
              Navigator.of(context).maybePop();
            },
      ),

      titleSpacing: 0,

      title: Row(
        children: [
          ProfileAvatar(
            name: contact.displayName,
            imageUrl: contact.avatarUrl,
            size: 40,

            status: contact.isOnline
                ? AvatarStatus.online
                : AvatarStatus.offline,
          ),

          const SizedBox(width: AppConstants.spacingSm),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  contact.displayName,

                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,

                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  presence,

                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,

                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),

      actions: [
        IconButton(
          key: const Key('chat_call_button'),

          tooltip: 'Verify identity by phone',

          onPressed: onCallPressed,

          icon: Icon(Icons.call_outlined, color: colorScheme.primary),
        ),

        const SizedBox(width: AppConstants.spacingXs),
      ],
    );
  }
}
