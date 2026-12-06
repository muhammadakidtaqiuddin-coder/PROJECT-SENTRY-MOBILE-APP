import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_time_utils.dart';

import '../../models/risk_assessment.dart';
import '../../models/risk_level.dart';

import '../../widgets/common/profile_avatar.dart';
import '../../widgets/security/risk_status_indicator.dart';
import '../../widgets/security/risk_signal_tile.dart';

class RiskDetailsScreen extends StatelessWidget {
  const RiskDetailsScreen({
    super.key,
    required this.contactName,
    required this.assessment,
  });

  final String contactName;
  final RiskAssessment assessment;

  Color get _riskColor {
    switch (assessment.level) {
      case RiskLevel.low:
        return AppColors.success;

      case RiskLevel.medium:
        return AppColors.caution;

      case RiskLevel.high:
        return AppColors.danger;
    }
  }

  Widget _buildSection({
    required BuildContext context,
    required String title,
    required Widget child,
  }) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(AppConstants.cardPadding),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              title,

              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: AppConstants.spacingMd),

            child,
          ],
        ),
      ),
    );
  }

  Widget _buildContactSummary(BuildContext context) {
    final theme = Theme.of(context);

    return _buildSection(
      context: context,
      title: 'Account assessment',

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              ProfileAvatar(name: contactName, size: AppConstants.avatarLg),

              const SizedBox(width: AppConstants.spacingMd),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(contactName, style: theme.textTheme.titleLarge),

                    const SizedBox(height: AppConstants.spacingSm),

                    RiskStatusIndicator(level: assessment.level, showLow: true),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: AppConstants.spacingMd),

          Text(
            assessment.summary,

            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildRiskScore(BuildContext context) {
    final theme = Theme.of(context);
    final score = assessment.riskScore;

    return _buildSection(
      context: context,
      title: 'Risk assessment',

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text('Risk score'),

          const SizedBox(height: AppConstants.spacingSm),

          if (score == null)
            const Text('Score unavailable')
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,

              textBaseline: TextBaseline.alphabetic,

              children: [
                Text(
                  score.toStringAsFixed(2),

                  style: theme.textTheme.displayLarge,
                ),

                const SizedBox(width: 6),

                const Text('/ 1.00'),
              ],
            ),

            const SizedBox(height: AppConstants.spacingSm),

            ClipRRect(
              borderRadius: BorderRadius.circular(8),

              child: LinearProgressIndicator(
                value: score,
                minHeight: 10,
                color: _riskColor,

                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ],

          const SizedBox(height: AppConstants.spacingMd),

          Text(
            'The risk score is a normalized assessment '
            'value, not a confirmed probability of '
            'account takeover.',

            style: theme.textTheme.bodySmall,
          ),

          const Divider(height: 32),

          Text('Source: ${assessment.sourceLabel}'),

          const SizedBox(height: AppConstants.spacingSm),

          Text(
            'Assessed: '
            '${DateTimeUtils.formatDate(assessment.assessedAt)} '
            '${DateTimeUtils.formatTime(assessment.assessedAt)}',
          ),
        ],
      ),
    );
  }

  Widget _buildSignals(BuildContext context) {
    return _buildSection(
      context: context,
      title: 'Behavioural indicators',

      child: assessment.signals.isEmpty
          ? const Text(
              'No unusual behavioural indicators '
              'are listed in this assessment.',
            )
          : Column(
              children: [
                for (
                  int index = 0;
                  index < assessment.signals.length;
                  index++
                ) ...[
                  RiskSignalTile(signal: assessment.signals[index]),

                  if (index < assessment.signals.length - 1) const Divider(),
                ],
              ],
            ),
    );
  }

  Widget _buildActionTile({
    required BuildContext context,
    required IconData icon,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppConstants.spacingMd),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),

          const SizedBox(width: AppConstants.spacingSm),

          Expanded(child: Text(description)),
        ],
      ),
    );
  }

  Widget _buildRecommendations(BuildContext context) {
    return _buildSection(
      context: context,
      title: 'Recommended actions',

      child: Column(
        children: [
          _buildActionTile(
            context: context,

            icon: Icons.call_outlined,

            description:
                'Verify the sender using a previously '
                'trusted phone number or an independent '
                'communication channel.',
          ),

          _buildActionTile(
            context: context,

            icon: Icons.lock_outline,

            description:
                'Avoid sharing passwords, verification '
                'codes or sensitive personal information.',
          ),

          _buildActionTile(
            context: context,

            icon: Icons.payments_outlined,

            description:
                'Independently verify unexpected '
                'requests involving money or payments.',
          ),

          _buildActionTile(
            context: context,

            icon: Icons.info_outline,

            description:
                'Treat the warning as a risk indicator, '
                'not definitive proof of account compromise.',
          ),
        ],
      ),
    );
  }

  Widget _buildTransparencyNotice(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacingMd),

      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,

        borderRadius: BorderRadius.circular(AppConstants.radiusMd),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            assessment.isSimulated
                ? 'Prototype simulation'
                : 'About this assessment',

            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: AppConstants.spacingSm),

          Text(
            assessment.isSimulated
                ? 'This assessment uses simulated '
                      'behavioural indicators. It was not '
                      'generated by the SENTRY ML engine.'
                : 'This assessment represents an '
                      'estimated account risk and should '
                      'not be treated as proof of compromise.',

            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Risk details')),

      body: SafeArea(
        top: false,

        child: ListView(
          padding: const EdgeInsets.all(AppConstants.spacingMd),

          children: [
            _buildContactSummary(context),

            const SizedBox(height: AppConstants.spacingMd),

            _buildRiskScore(context),

            const SizedBox(height: AppConstants.spacingMd),

            _buildSignals(context),

            const SizedBox(height: AppConstants.spacingMd),

            _buildRecommendations(context),

            const SizedBox(height: AppConstants.spacingMd),

            _buildTransparencyNotice(context),

            const SizedBox(height: AppConstants.spacingLg),

            FilledButton(
              onPressed: () {
                Navigator.of(context).maybePop();
              },

              child: const Text('Back to conversation'),
            ),
          ],
        ),
      ),
    );
  }
}
