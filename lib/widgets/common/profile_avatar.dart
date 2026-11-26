import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

enum AvatarStatus { none, online, offline, suspicious, highRisk }

/// Reusable profile avatar with initials fallback.
class ProfileAvatar extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final double size;
  final AvatarStatus status;
  final VoidCallback? onTap;

  const ProfileAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = AppConstants.avatarMd,
    this.status = AvatarStatus.none,
    this.onTap,
  }) : assert(size > 0);

  String _getInitials() {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty) {
      return '?';
    }

    if (words.length == 1) {
      return words.first[0].toUpperCase();
    }

    return (words.first[0] + words.last[0]).toUpperCase();
  }

  Color _getStatusColor() {
    switch (status) {
      case AvatarStatus.online:
        return AppColors.success;

      case AvatarStatus.offline:
        return AppColors.textSecondary;

      case AvatarStatus.suspicious:
        return AppColors.caution;

      case AvatarStatus.highRisk:
        return AppColors.danger;

      case AvatarStatus.none:
        return AppColors.transparent;
    }
  }

  String _getStatusLabel() {
    switch (status) {
      case AvatarStatus.online:
        return 'Online';

      case AvatarStatus.offline:
        return 'Offline';

      case AvatarStatus.suspicious:
        return 'Suspicious activity';

      case AvatarStatus.highRisk:
        return 'Potential account compromise';

      case AvatarStatus.none:
        return '';
    }
  }

  Widget _buildInitials(bool isDark) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark ? AppColors.darkPurple : AppColors.lightPurple,
      ),
      child: Text(
        _getInitials(),
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w600,
          color: isDark ? AppColors.lightPurple : AppColors.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final isDark = theme.brightness == Brightness.dark;

    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;

    final indicatorSize = size * 0.28;

    final statusLabel = _getStatusLabel();

    final Widget avatar = Semantics(
      label: statusLabel.isEmpty
          ? 'Profile picture of $name'
          : 'Profile picture of $name, $statusLabel',
      button: onTap != null,
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          children: [
            ClipOval(
              child: hasImage
                  ? Image.network(
                      imageUrl!,
                      width: size,
                      height: size,
                      fit: BoxFit.cover,

                      errorBuilder: (context, error, stackTrace) {
                        return _buildInitials(isDark);
                      },

                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) {
                          return child;
                        }

                        return _buildInitials(isDark);
                      },
                    )
                  : _buildInitials(isDark),
            ),

            if (status != AvatarStatus.none)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: indicatorSize,
                  height: indicatorSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _getStatusColor(),
                    border: Border.all(
                      color: theme.scaffoldBackgroundColor,
                      width: 2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (onTap == null) {
      return avatar;
    }

    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppConstants.minimumTouchTarget,
          minHeight: AppConstants.minimumTouchTarget,
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: avatar),
      ),
    );
  }
}
