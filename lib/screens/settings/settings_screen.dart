import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';

import '../../navigation/app_routes.dart';

import '../../providers/messaging_controller.dart';
import '../../providers/security_controller.dart';

import '../../widgets/common/profile_avatar.dart';
import '../../widgets/common/custom_button.dart';

import 'developer_options_screen.dart';
import 'settings_detail_screens.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.messagingController,
    required this.securityController,
  });

  final MessagingController messagingController;
  final SecurityController securityController;

  // ==========================================
  // SETTINGS NAVIGATION
  // ==========================================

  void _openScreen(BuildContext context, Widget screen) {
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _openDeveloperOptions(BuildContext context) {
    if (!kDebugMode) {
      return;
    }

    _openScreen(
      context,

      DeveloperOptionsScreen(
        messagingController: messagingController,
        securityController: securityController,
      ),
    );
  }

  void _showAppearancePlaceholder(BuildContext context) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Appearance controls will be '
          'implemented in the next stage.',
        ),
      ),
    );
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log out?'),

          content: const Text(
            'Are you sure you want to log out '
            'of your account?',
          ),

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

    if (!context.mounted || confirmed != true) {
      return;
    }

    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  // ==========================================
  // PROFILE CARD
  // ==========================================

  Widget _buildProfile(BuildContext context) {
    final theme = Theme.of(context);

    final user = messagingController.currentUser;

    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(AppConstants.cardPadding),

        child: Row(
          children: [
            ProfileAvatar(
              name: user.displayName,
              imageUrl: user.avatarUrl,
              size: AppConstants.avatarLg,
            ),

            const SizedBox(width: AppConstants.spacingMd),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(user.displayName, style: theme.textTheme.titleLarge),

                  const SizedBox(height: AppConstants.spacingXs),

                  Text(user.email, style: theme.textTheme.bodyMedium),

                  const SizedBox(height: AppConstants.spacingXs),

                  Text('Prototype account', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // REUSABLE SETTINGS TILE
  // ==========================================

  Widget _buildSettingsTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Key? key,
  }) {
    return ListTile(
      key: key,

      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),

      title: Text(title),

      subtitle: Text(subtitle),

      trailing: const Icon(Icons.chevron_right),

      onTap: onTap,
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppConstants.spacingSm),

      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  // ==========================================
  // PREFERENCES
  // ==========================================

  Widget _buildPreferences(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,

      child: Column(
        children: [
          _buildSettingsTile(
            key: const Key('account_settings_tile'),

            context: context,
            icon: Icons.person_outline,
            title: 'Account',
            subtitle: 'Manage your profile',

            onTap: () {
              _openScreen(
                context,

                AccountSettingsScreen(user: messagingController.currentUser),
              );
            },
          ),

          const Divider(height: 1),

          _buildSettingsTile(
            key: const Key('security_settings_tile'),

            context: context,
            icon: Icons.shield_outlined,
            title: 'Security',
            subtitle: 'Account risk and protection',

            onTap: () {
              _openScreen(
                context,

                SecuritySettingsScreen(
                  messagingController: messagingController,

                  securityController: securityController,
                ),
              );
            },
          ),

          const Divider(height: 1),

          _buildSettingsTile(
            key: const Key('notification_settings_tile'),

            context: context,
            icon: Icons.notifications_outlined,
            title: 'Notifications',
            subtitle: 'Notification preferences',

            onTap: () {
              _openScreen(context, const NotificationSettingsScreen());
            },
          ),

          const Divider(height: 1),

          _buildSettingsTile(
            key: const Key('privacy_settings_tile'),

            context: context,
            icon: Icons.lock_outline,
            title: 'Privacy',
            subtitle: 'Data and privacy information',

            onTap: () {
              _openScreen(context, const PrivacySettingsScreen());
            },
          ),

          const Divider(height: 1),

          _buildSettingsTile(
            key: const Key('appearance_settings_tile'),

            context: context,
            icon: Icons.palette_outlined,
            title: 'Appearance',
            subtitle: 'Theme and display settings',

            onTap: () {
              _showAppearancePlaceholder(context);
            },
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SUPPORT AND INFORMATION
  // ==========================================

  Widget _buildSupport(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,

      child: Column(
        children: [
          _buildSettingsTile(
            key: const Key('help_settings_tile'),

            context: context,
            icon: Icons.help_outline,
            title: 'Help & Support',
            subtitle: 'Security and usage guidance',

            onTap: () {
              _openScreen(context, const HelpSupportScreen());
            },
          ),

          const Divider(height: 1),

          _buildSettingsTile(
            key: const Key('about_settings_tile'),

            context: context,
            icon: Icons.info_outline,
            title: 'About',
            subtitle: 'Application information',

            onTap: () {
              _openScreen(context, const AboutSettingsScreen());
            },
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DEVELOPER OPTIONS
  // ==========================================

  Widget _buildDeveloperOptions(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,

      child: _buildSettingsTile(
        key: const Key('developer_options_tile'),

        context: context,
        icon: Icons.code,
        title: 'Developer Options',
        subtitle: 'Research simulation tools',

        onTap: () {
          _openDeveloperOptions(context);
        },
      ),
    );
  }

  // ==========================================
  // MAIN SETTINGS SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      key: const Key('settings_list'),

      padding: const EdgeInsets.all(AppConstants.screenPadding),

      children: [
        _buildProfile(context),

        const SizedBox(height: AppConstants.spacingLg),

        _buildSectionTitle(context, 'Preferences'),

        _buildPreferences(context),

        const SizedBox(height: AppConstants.spacingLg),

        _buildSectionTitle(context, 'Support and information'),

        _buildSupport(context),

        if (kDebugMode) ...[
          const SizedBox(height: AppConstants.spacingLg),

          _buildSectionTitle(context, 'Development'),

          _buildDeveloperOptions(context),
        ],

        const SizedBox(height: AppConstants.spacingLg),

        CustomButton(
          label: 'Log Out',
          type: CustomButtonType.destructive,
          icon: Icons.logout,

          onPressed: () {
            _confirmLogout(context);
          },
        ),

        const SizedBox(height: AppConstants.spacingLg),

        Text(
          AppConstants.appName,

          textAlign: TextAlign.center,

          style: theme.textTheme.titleSmall,
        ),

        const SizedBox(height: AppConstants.spacingXs),

        Text(
          'Version ${AppConstants.appVersion}',

          textAlign: TextAlign.center,

          style: theme.textTheme.bodySmall,
        ),

        const SizedBox(height: AppConstants.spacingXs),

        Text(
          'SENTRY research prototype',

          textAlign: TextAlign.center,

          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
