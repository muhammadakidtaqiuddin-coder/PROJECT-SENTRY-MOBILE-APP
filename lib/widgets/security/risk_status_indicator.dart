import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/risk_level.dart';

class RiskStatusIndicator extends StatelessWidget {
  const RiskStatusIndicator({
    super.key,
    required this.level,
    this.showLow = false,
    this.showUnknown = false,
  });

  final RiskLevel? level;
  final bool showLow;
  final bool showUnknown;

  @override
  Widget build(BuildContext context) {
    if (level == null && !showUnknown) {
      return const SizedBox.shrink();
    }

    if (level == RiskLevel.low && !showLow) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;

    late final Color background;
    late final Color foreground;
    late final IconData icon;

    switch (level) {
      case RiskLevel.low:
        background = AppColors.successBackground;
        foreground = AppColors.successText;
        icon = Icons.shield_outlined;
        break;

      case RiskLevel.medium:
        background = AppColors.cautionBackground;
        foreground = AppColors.cautionText;
        icon = Icons.warning_amber_rounded;
        break;

      case RiskLevel.high:
        background = AppColors.dangerBackground;
        foreground = AppColors.dangerText;
        icon = Icons.gpp_maybe_outlined;
        break;

      case null:
        background = colorScheme.surfaceContainerHighest;
        foreground = colorScheme.onSurfaceVariant;
        icon = Icons.help_outline;
        break;
    }

    final label = level?.label ?? 'UNASSESSED';

    return Semantics(
      label: 'Account risk level: $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),

        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
        ),

        child: Row(
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(icon, size: 14, color: foreground),

            const SizedBox(width: 4),

            Text(
              label,

              style: TextStyle(
                color: foreground,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
