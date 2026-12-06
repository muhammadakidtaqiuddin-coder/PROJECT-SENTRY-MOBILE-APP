import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

import '../../models/risk_assessment.dart';

class RiskSignalTile extends StatelessWidget {
  const RiskSignalTile({super.key, required this.signal});

  final RiskSignal signal;

  IconData get _icon {
    switch (signal) {
      case RiskSignal.unusualLoginTime:
        return Icons.schedule_outlined;

      case RiskSignal.unfamiliarDevice:
        return Icons.devices_outlined;

      case RiskSignal.unusualMessagingRate:
        return Icons.speed_outlined;

      case RiskSignal.unusualRecipientPattern:
        return Icons.people_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSm),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 44,
            height: 44,

            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,

              borderRadius: BorderRadius.circular(AppConstants.radiusMd),
            ),

            child: Icon(_icon, color: colorScheme.onPrimaryContainer, size: 22),
          ),

          const SizedBox(width: AppConstants.spacingMd),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  signal.label,

                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: AppConstants.spacingXs),

                Text(
                  signal.description,

                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
