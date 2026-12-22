import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

import '../../providers/auth_scope.dart';
import '../../providers/user_profile_scope.dart';

import '../../widgets/common/custom_button.dart';

import 'edit_profile_screen.dart';

class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key, required this.uid});

  final String uid;

  // ==========================================
  // DATE FORMATTING
  // ==========================================

  String _formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    final localDate = date.toLocal();

    return '${localDate.day} '
        '${months[localDate.month - 1]} '
        '${localDate.year}';
  }

  // ==========================================
  // PROFILE REFRESH
  // ==========================================

  Future<void> _refreshProfile(BuildContext context) async {
    final controller = UserProfileScope.read(context);

    final authController = AuthScope.read(context);

    if (!authController.isAuthenticated ||
        authController.currentUser?.uid != uid ||
        controller.activeUid != uid ||
        controller.isLoading) {
      return;
    }

    await controller.refreshProfile();
  }

  // ==========================================
  // PROFILE EDITING
  // ==========================================

  Future<void> _openEditProfile(BuildContext context) async {
    final controller = UserProfileScope.read(context);

    final authController = AuthScope.read(context);

    if (!authController.isAuthenticated ||
        authController.currentUser?.uid != uid ||
        controller.activeUid != uid ||
        controller.profile?.uid != uid ||
        !controller.hasProfile ||
        controller.isLoading ||
        authController.isLoading) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => EditProfileScreen(uid: uid)),
    );
  }

  // ==========================================
  // INFORMATION ROW
  // ==========================================

  Widget _buildInformationRow({
    required IconData icon,
    required String label,
    required String value,
    Key? valueKey,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(value, key: valueKey),
    );
  }

  // ==========================================
  // UNAVAILABLE PROFILE
  // ==========================================

  Widget _buildUnavailableScreen(
    BuildContext context, {
    required bool canRefresh,
    required bool isLoading,
    String? message,
  }) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.screenPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading)
                  const CircularProgressIndicator()
                else
                  const Icon(Icons.error_outline, size: 64),

                const SizedBox(height: AppConstants.spacingLg),

                Text(
                  isLoading ? 'Loading your profile...' : 'Profile unavailable',
                  textAlign: TextAlign.center,
                ),

                if (!isLoading && message != null) ...[
                  const SizedBox(height: AppConstants.spacingMd),

                  Text(message, textAlign: TextAlign.center),
                ],

                if (canRefresh && !isLoading) ...[
                  const SizedBox(height: AppConstants.spacingLg),

                  CustomButton(
                    key: const Key('user_profile_recovery_button'),
                    label: 'Try Again',
                    onPressed: () => _refreshProfile(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // USER INTERFACE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final authController = AuthScope.of(context);

    final profileController = UserProfileScope.of(context);

    final user = authController.currentUser;

    final profile = profileController.profile;

    final validSession =
        authController.isAuthenticated &&
        user?.uid == uid &&
        profileController.activeUid == uid;

    if (!validSession) {
      return _buildUnavailableScreen(
        context,
        canRefresh: false,
        isLoading: false,
        message: 'Your session has changed.',
      );
    }

    if (!profileController.hasProfile ||
        profile == null ||
        profile.uid != uid) {
      return _buildUnavailableScreen(
        context,
        canRefresh: true,
        isLoading: profileController.isLoading,
        message: profileController.errorMessage,
      );
    }

    final isBusy = profileController.isLoading || authController.isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.screenPadding),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 48,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      foregroundColor: theme.colorScheme.onPrimaryContainer,
                      child: const Icon(Icons.person_outline, size: 48),
                    ),
                  ),

                  const SizedBox(height: AppConstants.spacingLg),

                  Text(
                    profile.displayName,
                    key: const Key('user_profile_display_name'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: AppConstants.spacingSm),

                  Text(
                    'PROJECT SENTRY account',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),

                  const SizedBox(height: AppConstants.spacingXl),

                  Text(
                    'ACCOUNT INFORMATION',
                    style: theme.textTheme.labelLarge,
                  ),

                  const SizedBox(height: AppConstants.spacingMd),

                  Card(
                    child: Column(
                      children: [
                        if (profile.hasSentryId) ...[
                          ListTile(
                            title: const Text('SENTRY ID'),
                            subtitle: SelectableText(profile.sentryId!),
                            trailing: IconButton(
                              tooltip: 'Copy SENTRY ID',
                              icon: const Icon(Icons.copy),
                              onPressed: isBusy
                                  ? null
                                  : () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: profile.sentryId!),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text('SENTRY ID copied.'),
                                          ),
                                        );
                                      }
                                    },
                            ),
                          ),
                          const Divider(height: 1),
                        ],
                        _buildInformationRow(
                          icon: Icons.person_outline,
                          label: 'Display name',
                          value: profile.displayName,
                          valueKey: const Key('user_profile_name_value'),
                        ),

                        const Divider(height: 1),

                        _buildInformationRow(
                          icon: Icons.email_outlined,
                          label: 'Email address',
                          value: user?.email ?? 'Email unavailable',
                          valueKey: const Key('user_profile_email_value'),
                        ),

                        const Divider(height: 1),

                        _buildInformationRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'Member since',
                          value: _formatDate(profile.createdAt),
                          valueKey: const Key('user_profile_created_at'),
                        ),
                      ],
                    ),
                  ),

                  if (profileController.errorMessage != null) ...[
                    const SizedBox(height: AppConstants.spacingMd),

                    Text(
                      profileController.errorMessage!,
                      key: const Key('user_profile_error_message'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],

                  const SizedBox(height: AppConstants.spacingXl),

                  CustomButton(
                    key: const Key('user_profile_edit_button'),
                    label: 'Edit Profile',
                    icon: Icons.edit_outlined,
                    onPressed: isBusy ? null : () => _openEditProfile(context),
                  ),

                  const SizedBox(height: AppConstants.spacingMd),

                  CustomButton(
                    key: const Key('user_profile_refresh_button'),
                    label: 'Refresh Profile',
                    type: CustomButtonType.outlined,
                    icon: Icons.refresh,
                    isLoading: profileController.isLoading,
                    loadingLabel: 'Refreshing...',
                    onPressed: isBusy ? null : () => _refreshProfile(context),
                  ),

                  const SizedBox(height: AppConstants.spacingLg),

                  Text(
                    'Your email address is managed by '
                    'Firebase Authentication.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
