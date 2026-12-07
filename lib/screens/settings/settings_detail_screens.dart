import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

import '../../models/user_model.dart';
import '../../models/risk_level.dart';

import '../../providers/messaging_controller.dart';
import '../../providers/security_controller.dart';

import '../../widgets/common/profile_avatar.dart';
import '../../widgets/common/sentry_logo.dart';
import '../../widgets/security/risk_status_indicator.dart';

import '../security/risk_details_screen.dart';

import 'preference_screens.dart';

// ==========================================
// REUSABLE SETTINGS PAGE
// ==========================================

class SettingsDetailPage extends StatelessWidget {
  const SettingsDetailPage({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),

      body: SafeArea(
        top: false,

        child: ListView(
          padding: const EdgeInsets.all(AppConstants.screenPadding),

          children: [
            for (int index = 0; index < children.length; index++) ...[
              children[index],

              if (index < children.length - 1)
                const SizedBox(height: AppConstants.spacingMd),
            ],
          ],
        ),
      ),
    );
  }
}

// ==========================================
// REUSABLE INFORMATION CARD
// ==========================================

class SettingsInfoCard extends StatelessWidget {
  const SettingsInfoCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(AppConstants.cardPadding),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Container(
              width: 44,
              height: 44,

              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,

                borderRadius: BorderRadius.circular(AppConstants.radiusMd),
              ),

              child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
            ),

            const SizedBox(width: AppConstants.spacingMd),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    title,

                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: AppConstants.spacingSm),

                  Text(
                    description,

                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// ACCOUNT SETTINGS
// ==========================================

class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key, required this.user});

  final UserModel user;

  Widget _buildField({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final phone = user.phoneNumber;

    return SettingsDetailPage(
      title: 'Account',

      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.spacingLg),

            child: Column(
              children: [
                ProfileAvatar(
                  name: user.displayName,
                  imageUrl: user.avatarUrl,
                  size: AppConstants.avatarXl,
                ),

                const SizedBox(height: AppConstants.spacingMd),

                Text(user.displayName, style: theme.textTheme.titleLarge),

                const SizedBox(height: AppConstants.spacingXs),

                const Text('Prototype account'),
              ],
            ),
          ),
        ),

        Card(
          child: Column(
            children: [
              _buildField(
                label: 'Full name',
                value: user.displayName,
                icon: Icons.person_outline,
              ),

              const Divider(height: 1),

              _buildField(
                label: 'Email address',
                value: user.email,
                icon: Icons.email_outlined,
              ),

              const Divider(height: 1),

              _buildField(
                label: 'Phone number',
                value: phone == null || phone.trim().isEmpty
                    ? 'Not registered'
                    : phone,
                icon: Icons.phone_outlined,
              ),

              const Divider(height: 1),

              _buildField(
                label: 'Authentication',
                value: 'Mock session',
                icon: Icons.lock_outline,
              ),
            ],
          ),
        ),

        const SettingsInfoCard(
          title: 'Profile management',

          description:
              'Account information is read-only '
              'during the local prototype stage. '
              'Profile editing and verified account '
              'management will be introduced during '
              'Firebase integration.',

          icon: Icons.info_outline,
        ),
      ],
    );
  }
}

// ==========================================
// SECURITY SETTINGS
// ==========================================

class SecuritySettingsScreen extends StatelessWidget {
  const SecuritySettingsScreen({
    super.key,
    required this.messagingController,
    required this.securityController,
  });

  final MessagingController messagingController;
  final SecurityController securityController;

  Widget _buildRiskCount({
    required BuildContext context,
    required String label,
    required int count,
    required Color foreground,
    required Color background,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: AppConstants.spacingMd,
        ),

        decoration: BoxDecoration(
          color: background,

          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
        ),

        child: Column(
          children: [
            Text(
              '$count',

              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
            ),

            const SizedBox(height: AppConstants.spacingXs),

            Text(
              label,

              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAssessment(BuildContext context, UserModel contact) {
    final assessment = securityController.getAssessment(contact.id);

    if (assessment == null) {
      return;
    }

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RiskDetailsScreen(
          contactName: contact.displayName,
          assessment: assessment,
        ),
      ),
    );
  }

  Widget _buildContactAssessment(BuildContext context, UserModel contact) {
    final assessment = securityController.getAssessment(contact.id);

    return ListTile(
      key: ValueKey('security_contact_${contact.id}'),

      leading: ProfileAvatar(
        name: contact.displayName,
        imageUrl: contact.avatarUrl,
        size: AppConstants.avatarSm,
      ),

      title: Text(contact.displayName),

      subtitle: Text(assessment?.sourceLabel ?? 'No assessment available'),

      trailing: RiskStatusIndicator(
        level: assessment?.level,
        showLow: true,
        showUnknown: true,
      ),

      onTap: assessment == null
          ? null
          : () {
              _openAssessment(context, contact);
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([messagingController, securityController]),

      builder: (context, child) {
        final contacts = messagingController.contacts;

        int lowCount = 0;
        int mediumCount = 0;
        int highCount = 0;
        int unknownCount = 0;

        for (final contact in contacts) {
          switch (securityController.getRiskLevel(contact.id)) {
            case RiskLevel.low:
              lowCount++;
              break;

            case RiskLevel.medium:
              mediumCount++;
              break;

            case RiskLevel.high:
              highCount++;
              break;

            case null:
              unknownCount++;
              break;
          }
        }

        return SettingsDetailPage(
          title: 'Security',

          children: [
            const SettingsInfoCard(
              title: 'SENTRY security overview',

              description:
                  'Review the current account risk '
                  'assessments associated with your '
                  'fictional contacts. All existing '
                  'assessments are simulated.',

              icon: Icons.shield_outlined,
            ),

            Row(
              children: [
                _buildRiskCount(
                  context: context,
                  label: 'LOW',
                  count: lowCount,
                  foreground: AppColors.successText,
                  background: AppColors.successBackground,
                ),

                const SizedBox(width: 8),

                _buildRiskCount(
                  context: context,
                  label: 'MEDIUM',
                  count: mediumCount,
                  foreground: AppColors.cautionText,
                  background: AppColors.cautionBackground,
                ),

                const SizedBox(width: 8),

                _buildRiskCount(
                  context: context,
                  label: 'HIGH',
                  count: highCount,
                  foreground: AppColors.dangerText,
                  background: AppColors.dangerBackground,
                ),
              ],
            ),

            if (unknownCount > 0) Text('Unassessed accounts: $unknownCount'),

            Text(
              'Flagged accounts: '
              '${mediumCount + highCount}',

              key: const Key('flagged_account_count'),

              style: Theme.of(context).textTheme.titleMedium,
            ),

            Card(
              margin: EdgeInsets.zero,

              child: Column(
                children: [
                  for (int index = 0; index < contacts.length; index++) ...[
                    _buildContactAssessment(context, contacts[index]),

                    if (index < contacts.length - 1) const Divider(height: 1),
                  ],

                  if (contacts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),

                      child: Text('No contacts available.'),
                    ),
                ],
              ),
            ),

            const SettingsInfoCard(
              title: 'Risk interpretation',

              description:
                  'LOW risk does not guarantee account '
                  'safety. MEDIUM and HIGH indicate '
                  'elevated assessed risk, not confirmed '
                  'account takeover.',

              icon: Icons.info_outline,
            ),

            const SettingsInfoCard(
              title: 'Detection engine status',

              description:
                  'SENTRY ML engine: Not connected.\n'
                  'Assessment source: Simulated data.',

              icon: Icons.analytics_outlined,
            ),
          ],
        );
      },
    );
  }
}

// ==========================================
// NOTIFICATION SETTINGS
// ==========================================

class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SettingsDetailPage(
      title: 'Notifications',

      children: [
        SettingsInfoCard(
          title: 'Notification preferences',

          description:
              'Configure your local preferences '
              'for future message notifications.',

          icon: Icons.notifications_outlined,
        ),

        NotificationPreferencesPanel(),

        SettingsInfoCard(
          title: 'Security warnings',

          description:
              'Recipient-facing account risk warnings '
              'remain available independently of '
              'ordinary notification preferences.',

          icon: Icons.shield_outlined,
        ),

        SettingsInfoCard(
          title: 'Prototype limitation',

          description:
              'Actual push notifications and sound '
              'delivery are not implemented yet. '
              'These controls currently update '
              'local preference state only.',

          icon: Icons.info_outline,
        ),
      ],
    );
  }
}

// ==========================================
// PRIVACY SETTINGS
// ==========================================

class PrivacySettingsScreen extends StatelessWidget {
  const PrivacySettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SettingsDetailPage(
      title: 'Privacy',

      children: [
        SettingsInfoCard(
          title: 'Privacy-preserving detection',

          description:
              'The proposed SENTRY detection engine '
              'is designed to evaluate account behaviour '
              'without analysing message content.',

          icon: Icons.shield_outlined,
        ),

        SettingsInfoCard(
          title: 'Message content',

          description:
              'Message text is used for the messaging '
              'interface. It is not provided to the '
              'current simulated risk assessment system.',

          icon: Icons.chat_bubble_outline,
        ),

        SettingsInfoCard(
          title: 'Planned behavioural telemetry',

          description:
              'Future detection features may include '
              'login timing, device context, messaging '
              'frequency and recipient interaction '
              'patterns. Telemetry collection is not '
              'implemented in the current stage.',

          icon: Icons.analytics_outlined,
        ),

        SettingsInfoCard(
          title: 'Current data storage',

          description:
              'Mock messages, fictional contacts and '
              'simulated risk assessments are held '
              'in local application memory. Session '
              'data resets when the mock session ends.',

          icon: Icons.storage_outlined,
        ),

        SettingsInfoCard(
          title: 'Backend connectivity',

          description:
              'Firebase and the SENTRY API are not '
              'connected in the current prototype.',

          icon: Icons.cloud_off_outlined,
        ),

        SettingsInfoCard(
          title: 'Research transparency',

          description:
              'Simulated assessments are used for '
              'controlled demonstrations. They are not '
              'evidence that a real account has been '
              'compromised.',

          icon: Icons.info_outline,
        ),
      ],
    );
  }
}

// ==========================================
// HELP AND SUPPORT
// ==========================================

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  Widget _buildQuestion(String question, String answer) {
    return Card(
      margin: EdgeInsets.zero,

      child: ExpansionTile(
        title: Text(question),

        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),

        children: [Align(alignment: Alignment.centerLeft, child: Text(answer))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SettingsDetailPage(
      title: 'Help & Support',

      children: [
        const SettingsInfoCard(
          title: 'Security guidance',

          description:
              'Learn how to interpret account risk '
              'warnings and independently verify '
              'unexpected requests.',

          icon: Icons.help_outline,
        ),

        _buildQuestion(
          'What does LOW risk mean?',

          'No elevated risk was identified in the '
              'assessment. This does not guarantee '
              'that an account is safe.',
        ),

        _buildQuestion(
          'What does MEDIUM risk mean?',

          'Unusual account behaviour has been '
              'identified. Verify unexpected requests '
              'before responding.',
        ),

        _buildQuestion(
          'What does HIGH risk mean?',

          'The assessed account may be compromised. '
              'Verify the sender independently before '
              'sharing sensitive information or acting '
              'on unexpected requests.',
        ),

        _buildQuestion(
          'How should I verify a sender?',

          'Contact the sender using a previously '
              'trusted phone number or another independent '
              'communication channel. Do not rely only '
              'on contact information provided in an '
              'unexpected message.',
        ),

        _buildQuestion(
          'Does the call button place a real call?',

          'No. The current call button displays '
              'identity verification guidance. Actual '
              'telephone calling is not implemented.',
        ),

        _buildQuestion(
          'Does SENTRY read my messages?',

          'The proposed detection engine is designed '
              'to use behavioural indicators rather than '
              'message content. The current prototype '
              'uses predefined simulated assessments.',
        ),

        _buildQuestion(
          'Are the risk assessments real?',

          'No. The current assessments are simulated '
              'for research demonstrations. The machine '
              'learning engine has not been integrated.',
        ),
      ],
    );
  }
}

// ==========================================
// ABOUT SCREEN
// ==========================================

class AboutSettingsScreen extends StatelessWidget {
  const AboutSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SettingsDetailPage(
      title: 'About',

      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.spacingLg),

            child: Column(
              children: [
                const SentryLogo(size: 96, showTitle: false),

                const SizedBox(height: AppConstants.spacingMd),

                Text(
                  AppConstants.appName,

                  textAlign: TextAlign.center,

                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: AppConstants.spacingXs),

                Text('Version ${AppConstants.appVersion}'),

                const SizedBox(height: AppConstants.spacingMd),

                const Text(
                  'A research prototype for '
                  'privacy-preserving account '
                  'takeover detection.',

                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),

        const SettingsInfoCard(
          title: 'Research objective',

          description:
              'Investigate behavioural account risk '
              'assessment and recipient-facing warnings '
              'within an individual messaging '
              'application.',

          icon: Icons.school_outlined,
        ),

        const SettingsInfoCard(
          title: 'Application framework',

          description:
              'Flutter and Dart are used to implement '
              'the mobile application and its '
              'user interface.',

          icon: Icons.phone_android,
        ),

        const SettingsInfoCard(
          title: 'Planned backend',

          description:
              'Firebase Authentication, Cloud Firestore '
              'and a Python-based Flask API.',

          icon: Icons.cloud_outlined,
        ),

        const SettingsInfoCard(
          title: 'Planned machine learning',

          description:
              'Random Forest classification and '
              'Isolation Forest anomaly detection '
              'are planned for behavioural risk '
              'assessment and evaluation.',

          icon: Icons.psychology_outlined,
        ),

        const SettingsInfoCard(
          title: 'Prototype status',

          description:
              'Local messaging, security warnings and '
              'developer simulations are implemented '
              'at the application layer. Backend '
              'and ML integration remain pending.',

          icon: Icons.science_outlined,
        ),
      ],
    );
  }
}
