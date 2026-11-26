import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// Reusable PROJECT SENTRY branding component.
class SentryLogo extends StatelessWidget {
  final double size;
  final bool showTitle;
  final bool showTagline;
  final bool whiteText;

  const SentryLogo({
    super.key,
    this.size = 96,
    this.showTitle = true,
    this.showTagline = false,
    this.whiteText = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final titleColor = whiteText ? AppColors.white : colorScheme.onSurface;

    final taglineColor = whiteText
        ? AppColors.lightPurple
        : colorScheme.onSurfaceVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size * 1.08,
          child: const CustomPaint(painter: _SentryLogoPainter()),
        ),

        if (showTitle) ...[
          const SizedBox(height: AppConstants.spacingMd),
          Text(
            AppConstants.appName,
            textAlign: TextAlign.center,
            style: AppTypography.headlineLarge.copyWith(
              color: titleColor,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],

        if (showTagline) ...[
          const SizedBox(height: AppConstants.spacingSm),
          Text(
            AppConstants.appTagline,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium.copyWith(color: taglineColor),
          ),
        ],
      ],
    );
  }
}

/// Draws the shield and message bubble without image assets.
class _SentryLogoPainter extends CustomPainter {
  const _SentryLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    canvas.scale(size.width / 120, size.height / 130);

    final shield = Path()
      ..moveTo(60, 6)
      ..lineTo(106, 24)
      ..lineTo(102, 66)
      ..quadraticBezierTo(99, 100, 60, 122)
      ..quadraticBezierTo(21, 100, 18, 66)
      ..lineTo(14, 24)
      ..close();

    final shieldPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.secondary, AppColors.primary, AppColors.darkPurple],
      ).createShader(const Rect.fromLTWH(0, 0, 120, 130));

    canvas.drawPath(shield, shieldPaint);

    // Inner shield outline.
    final outline = Path()
      ..moveTo(60, 18)
      ..lineTo(94, 31)
      ..lineTo(91, 65)
      ..quadraticBezierTo(88, 91, 60, 108)
      ..quadraticBezierTo(32, 91, 29, 65)
      ..lineTo(26, 31)
      ..close();

    final outlinePaint = Paint()
      ..color = AppColors.lightPurple.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(outline, outlinePaint);

    // Message bubble.
    final bubble = Path()
      ..moveTo(41, 41)
      ..lineTo(79, 41)
      ..quadraticBezierTo(87, 41, 87, 49)
      ..lineTo(87, 69)
      ..quadraticBezierTo(87, 77, 79, 77)
      ..lineTo(55, 77)
      ..lineTo(42, 89)
      ..lineTo(42, 77)
      ..lineTo(41, 77)
      ..quadraticBezierTo(33, 77, 33, 69)
      ..lineTo(33, 49)
      ..quadraticBezierTo(33, 41, 41, 41)
      ..close();

    canvas.drawPath(bubble, Paint()..color = AppColors.white);

    // Message detail.
    final messagePaint = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(47, 59), const Offset(73, 59), messagePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SentryLogoPainter oldDelegate) {
    return false;
  }
}
