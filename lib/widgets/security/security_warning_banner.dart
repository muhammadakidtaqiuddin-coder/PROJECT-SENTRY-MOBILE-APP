import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

import '../../models/risk_assessment.dart';
import '../../models/risk_level.dart';

class SecurityWarningBanner extends StatelessWidget {
  const SecurityWarningBanner({
    super.key,
    required this.assessment,
    required this.onViewDetails,
  });

  final RiskAssessment? assessment;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final currentAssessment = assessment;

    // LOW and unavailable assessments do not
    // display an elevated-risk warning banner.
    if (currentAssessment == null || !currentAssessment.requiresWarning) {
      return const SizedBox.shrink();
    }

    final isHigh = currentAssessment.level == RiskLevel.high;

    final background = isHigh
        ? AppColors.dangerBackground
        : AppColors.cautionBackground;

    final foreground = isHigh ? AppColors.dangerText : AppColors.cautionText;

    final borderColor = isHigh ? AppColors.danger : AppColors.caution;

    final theme = Theme.of(context);

    return Semantics(
      container: true,
      liveRegion: true,

      child: Container(
        key: const Key('security_warning_banner'),

        margin: const EdgeInsets.fromLTRB(
          AppConstants.spacingMd,
          AppConstants.spacingSm,
          AppConstants.spacingMd,
          AppConstants.spacingXs,
        ),

        padding: const EdgeInsets.all(AppConstants.spacingMd),

        decoration: BoxDecoration(
          color: background,

          borderRadius: BorderRadius.circular(AppConstants.radiusMd),

          border: Border.all(color: borderColor),
        ),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Icon(
                  isHigh
                      ? Icons.gpp_maybe_outlined
                      : Icons.warning_amber_rounded,

                  size: 24,
                  color: foreground,
                ),

                const SizedBox(width: AppConstants.spacingSm),

                Expanded(
                  child: Text(
                    '${currentAssessment.level.label}'
                    ' — ${currentAssessment.level.title}',

                    style: theme.textTheme.titleSmall?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: AppConstants.spacingSm),

            Text(
              currentAssessment.summary,

              style: theme.textTheme.bodySmall?.copyWith(
                color: foreground,
                height: 1.5,
              ),
            ),

            const SizedBox(height: AppConstants.spacingXs),

            Wrap(
              spacing: AppConstants.spacingSm,

              crossAxisAlignment: WrapCrossAlignment.center,

              children: [
                TextButton(
                  key: const Key('view_risk_details_button'),

                  onPressed: onViewDetails,

                  style: TextButton.styleFrom(foregroundColor: foreground),

                  child: const Text('View risk details'),
                ),

                Text(
                  currentAssessment.isSimulated
                      ? 'Simulated'
                      : 'SENTRY assessment',

                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
