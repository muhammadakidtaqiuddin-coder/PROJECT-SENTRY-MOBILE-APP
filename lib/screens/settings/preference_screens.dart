import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

import '../../providers/preferences_controller.dart';

// ==========================================
// REUSABLE PREFERENCES CONSUMER
// ==========================================

class PreferencesConsumer extends StatefulWidget {
  const PreferencesConsumer({super.key, required this.builder});

  final Widget Function(BuildContext context, PreferencesController controller)
  builder;

  @override
  State<PreferencesConsumer> createState() => _PreferencesConsumerState();
}

class _PreferencesConsumerState extends State<PreferencesConsumer> {
  // Supports isolated widget tests that do
  // not launch the complete application.
  final PreferencesController _fallbackController = PreferencesController();

  @override
  void dispose() {
    _fallbackController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = PreferencesScope.maybeOf(context) ?? _fallbackController;

    return ListenableBuilder(
      listenable: controller,

      builder: (context, child) {
        return widget.builder(context, controller);
      },
    );
  }
}

// ==========================================
// APPEARANCE SETTINGS
// ==========================================

class AppearanceSettingsScreen extends StatelessWidget {
  const AppearanceSettingsScreen({super.key});

  Widget _buildThemeOption({
    required BuildContext context,
    required PreferencesController controller,
    required ThemeMode mode,
    required String title,
    required String description,
    required IconData icon,
  }) {
    final theme = Theme.of(context);

    final selected = controller.themeMode == mode;

    return ListTile(
      key: ValueKey('theme_option_${mode.name}'),

      selected: selected,

      leading: Icon(icon, color: theme.colorScheme.primary),

      title: Text(title),

      subtitle: Text(description),

      trailing: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,

        color: selected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant,
      ),

      onTap: () {
        controller.setThemeMode(mode);
      },
    );
  }

  Widget _buildThemePreview(BuildContext context) {
    final theme = Theme.of(context);

    final isDark = theme.brightness == Brightness.dark;

    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(AppConstants.cardPadding),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text('Theme preview', style: theme.textTheme.titleMedium),

            const SizedBox(height: AppConstants.spacingMd),

            Align(
              alignment: Alignment.centerLeft,

              child: Container(
                padding: const EdgeInsets.all(12),

                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkIncomingBubble
                      : AppColors.incomingBubble,

                  borderRadius: BorderRadius.circular(12),
                ),

                child: Text(
                  'Hello! How are you?',

                  style: TextStyle(
                    color: isDark ? AppColors.darkText : AppColors.textPrimary,
                  ),
                ),
              ),
            ),

            const SizedBox(height: AppConstants.spacingSm),

            Align(
              alignment: Alignment.centerRight,

              child: Container(
                padding: const EdgeInsets.all(12),

                decoration: BoxDecoration(
                  color: AppColors.outgoingBubble,

                  borderRadius: BorderRadius.circular(12),
                ),

                child: const Text(
                  'I am doing well!',

                  style: TextStyle(color: AppColors.outgoingBubbleText),
                ),
              ),
            ),

            const SizedBox(height: AppConstants.spacingMd),

            Container(
              padding: const EdgeInsets.all(12),

              decoration: BoxDecoration(
                color: AppColors.cautionBackground,

                borderRadius: BorderRadius.circular(12),
              ),

              child: const Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,

                    color: AppColors.cautionText,
                  ),

                  SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      'MEDIUM — Unusual activity',

                      style: TextStyle(
                        color: AppColors.cautionText,

                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppConstants.spacingSm),

            Text(
              'Illustrative security warning.',

              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmReset(
    BuildContext context,
    PreferencesController controller,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Reset preferences?'),

          content: const Text(
            'Restore the default theme and '
            'notification preferences?',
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

              child: const Text('Reset'),
            ),
          ],
        );
      },
    );

    if (!context.mounted || confirmed != true) {
      return;
    }

    controller.resetPreferences();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Default preferences restored.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PreferencesConsumer(
      builder: (context, controller) {
        final theme = Theme.of(context);

        return Scaffold(
          appBar: AppBar(title: const Text('Appearance')),

          body: SafeArea(
            top: false,

            child: ListView(
              key: const Key('appearance_settings_list'),

              padding: const EdgeInsets.all(AppConstants.screenPadding),

              children: [
                Text('Application theme', style: theme.textTheme.titleMedium),

                const SizedBox(height: AppConstants.spacingSm),

                Card(
                  margin: EdgeInsets.zero,

                  child: Column(
                    children: [
                      _buildThemeOption(
                        context: context,
                        controller: controller,
                        mode: ThemeMode.system,
                        title: 'System',

                        description: 'Follow device appearance',

                        icon: Icons.settings_outlined,
                      ),

                      const Divider(height: 1),

                      _buildThemeOption(
                        context: context,
                        controller: controller,
                        mode: ThemeMode.light,
                        title: 'Light',

                        description: 'Always use light mode',

                        icon: Icons.light_mode_outlined,
                      ),

                      const Divider(height: 1),

                      _buildThemeOption(
                        context: context,
                        controller: controller,
                        mode: ThemeMode.dark,
                        title: 'Dark',

                        description: 'Always use dark mode',

                        icon: Icons.dark_mode_outlined,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppConstants.spacingMd),

                Text(
                  'Selected theme: '
                  '${controller.themeLabel}',

                  key: const Key('selected_theme_label'),

                  style: theme.textTheme.bodyMedium,
                ),

                const SizedBox(height: AppConstants.spacingLg),

                _buildThemePreview(context),

                const SizedBox(height: AppConstants.spacingLg),

                OutlinedButton.icon(
                  key: const Key('reset_preferences_button'),

                  onPressed: () {
                    _confirmReset(context, controller);
                  },

                  icon: const Icon(Icons.restart_alt),

                  label: const Text('Restore default preferences'),
                ),

                const SizedBox(height: AppConstants.spacingMd),

                Text(
                  'Preferences are maintained during '
                  'the current application session.',

                  textAlign: TextAlign.center,

                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ==========================================
// NOTIFICATION PREFERENCES PANEL
// ==========================================

class NotificationPreferencesPanel extends StatelessWidget {
  const NotificationPreferencesPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return PreferencesConsumer(
      builder: (context, controller) {
        final theme = Theme.of(context);

        return Card(
          margin: EdgeInsets.zero,

          child: Column(
            children: [
              SwitchListTile(
                key: const Key('message_notifications_switch'),

                secondary: const Icon(Icons.notifications_outlined),

                title: const Text('Message notifications'),

                subtitle: const Text(
                  'Preference for future '
                  'message notifications',
                ),

                value: controller.messageNotifications,

                onChanged: controller.setMessageNotifications,
              ),

              const Divider(height: 1),

              SwitchListTile(
                key: const Key('notification_sounds_switch'),

                secondary: const Icon(Icons.volume_up_outlined),

                title: const Text('Notification sounds'),

                subtitle: const Text('Play sounds for future notifications'),

                value: controller.effectiveNotificationSounds,

                onChanged: controller.messageNotifications
                    ? controller.setNotificationSounds
                    : null,
              ),

              const Divider(height: 1),

              ListTile(
                leading: Icon(
                  Icons.verified_user_outlined,

                  color: theme.colorScheme.primary,
                ),

                title: const Text('In-app security warnings'),

                subtitle: const Text(
                  'Always available when '
                  'elevated risk is identified',
                ),

                trailing: Icon(
                  Icons.lock_outline,

                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
