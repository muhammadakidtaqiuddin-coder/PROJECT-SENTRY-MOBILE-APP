
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

enum CustomButtonType {
  primary,
  outlined,
  text,
  destructive,
}

/// Reusable application button with loading support.
class CustomButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final CustomButtonType type;
  final IconData? icon;
  final bool isLoading;
  final bool isFullWidth;
  final String loadingLabel;

  const CustomButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.type = CustomButtonType.primary,
    this.icon,
    this.isLoading = false,
    this.isFullWidth = true,
    this.loadingLabel = 'Please wait...',
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final callback = isLoading
        ? null
        : onPressed;

    final loadingColor =
        type == CustomButtonType.outlined ||
                type == CustomButtonType.text
            ? colorScheme.primary
            : AppColors.white;

    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: loadingColor,
            ),
          ),
          const SizedBox(
            width: AppConstants.spacingSm,
          ),
        ] else if (icon != null) ...[
          Icon(
            icon,
            size: 20,
          ),
          const SizedBox(
            width: AppConstants.spacingSm,
          ),
        ],

        Flexible(
          child: Text(
            isLoading ? loadingLabel : label,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );

    late final Widget button;

    switch (type) {
      case CustomButtonType.primary:
        button = FilledButton(
          onPressed: callback,
          child: content,
        );
        break;

      case CustomButtonType.outlined:
        button = OutlinedButton(
          onPressed: callback,
          child: content,
        );
        break;

      case CustomButtonType.text:
        button = TextButton(
          onPressed: callback,
          child: content,
        );
        break;

      case CustomButtonType.destructive:
        button = FilledButton(
          onPressed: callback,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.white,
          ),
          child: content,
        );
        break;
    }

    return SizedBox(
      width: isFullWidth ? double.infinity : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppConstants.buttonHeight,
        ),
        child: button,
      ),
    );
  }
}
