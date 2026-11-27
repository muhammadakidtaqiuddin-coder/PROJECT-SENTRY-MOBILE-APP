import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../widgets/common/profile_avatar.dart';
import '../../widgets/common/custom_button.dart';

import '../../navigation/app_routes.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$feature settings will be available in Phase 2.7.'),
        ),
      );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log out?'),

          content: const Text('You will return to the sign-in screen.'),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancel'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Log Out'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    // Mock logout only.
    // Firebase sign-out will be implemented in Phase 3.
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  Widget _settingsTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListTile(
      leading: Icon(icon),

      title: Text(title),

      subtitle: Text(subtitle),

      trailing: const Icon(Icons.chevron_right),

      onTap: () {
        _showComingSoon(context, title);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingMd),

      children: [
        Padding(
          padding: const EdgeInsets.all(AppConstants.screenPadding),

          child: Row(
            children: [
              const ProfileAvatar(
                name: 'Demo User',
                size: AppConstants.avatarLg,
              ),

              const SizedBox(width: AppConstants.spacingMd),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text('Demo User', style: theme.textTheme.titleLarge),

                    const SizedBox(height: AppConstants.spacingXs),

                    Text('demo@example.com', style: theme.textTheme.bodyMedium),

                    const SizedBox(height: AppConstants.spacingXs),

                    Text('Prototype account', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),

        const Divider(),

        _settingsTile(
          context,
          icon: Icons.person_outline,
          title: 'Account',
          subtitle: 'Profile and account information',
        ),

        _settingsTile(
          context,
          icon: Icons.security_outlined,
          title: 'Security',
          subtitle: 'Account protection and risk alerts',
        ),

        _settingsTile(
          context,
          icon: Icons.notifications_outlined,
          title: 'Notifications',
          subtitle: 'Message and security notifications',
        ),

        _settingsTile(
          context,
          icon: Icons.lock_outline,
          title: 'Privacy',
          subtitle: 'Privacy preferences',
        ),

        _settingsTile(
          context,
          icon: Icons.palette_outlined,
          title: 'Appearance',
          subtitle: 'Application theme and display',
        ),

        _settingsTile(
          context,
          icon: Icons.help_outline,
          title: 'Help & Support',
          subtitle: 'Guidance and frequently asked questions',
        ),

        _settingsTile(
          context,
          icon: Icons.info_outline,
          title: 'About',
          subtitle: 'Application and project information',
        ),

        const Divider(),

        _settingsTile(
          context,
          icon: Icons.science_outlined,
          title: 'Developer Options',
          subtitle: 'Simulated scenarios and prototype testing',
        ),

        const SizedBox(height: AppConstants.spacingLg),

        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.screenPadding,
          ),

          child: CustomButton(
            label: 'Log Out',
            type: CustomButtonType.destructive,
            icon: Icons.logout,

            onPressed: () {
              _confirmLogout(context);
            },
          ),
        ),

        const SizedBox(height: AppConstants.spacingLg),

        Text(
          '${AppConstants.appName} v${AppConstants.appVersion}',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),

        const SizedBox(height: AppConstants.spacingXs),

        Text(
          'SENTRY integration planned',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),

        const SizedBox(height: AppConstants.spacingLg),
      ],
    );
  }
}
