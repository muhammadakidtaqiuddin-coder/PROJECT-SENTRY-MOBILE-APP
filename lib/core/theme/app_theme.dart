import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import 'app_colors.dart';
import 'app_typography.dart';

/// Application-wide light and dark themes.
class AppTheme {
  AppTheme._();

  static ThemeData get light => _buildTheme(Brightness.light);

  static ThemeData get dark => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;

    final Color backgroundColor = isDark
        ? AppColors.darkBackground
        : AppColors.background;

    final Color surfaceColor = isDark
        ? AppColors.darkSurface
        : AppColors.surface;

    final Color textColor = isDark ? AppColors.darkText : AppColors.textPrimary;

    final Color secondaryTextColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    final Color borderColor = isDark ? AppColors.darkBorder : AppColors.border;

    final Color primaryColor = isDark
        ? AppColors.lightPurple
        : AppColors.primary;

    final ColorScheme colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: primaryColor,
          onPrimary: isDark ? AppColors.darkPurple : AppColors.white,
          secondary: AppColors.secondary,
          surface: surfaceColor,
          onSurface: textColor,
          error: isDark ? const Color(0xFFFCA5A5) : AppColors.danger,
          outline: borderColor,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: backgroundColor,

      // ==================================================
      // TYPOGRAPHY
      // ==================================================
      textTheme: isDark
          ? AppTypography.darkTextTheme
          : AppTypography.lightTextTheme,

      // ==================================================
      // APP BAR
      // ==================================================
      appBarTheme: AppBarTheme(
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.headlineMedium.copyWith(color: textColor),
      ),

      // ==================================================
      // ELEVATED BUTTONS
      // ==================================================
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          elevation: 0,
          minimumSize: const Size(0, AppConstants.buttonHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingLg,
            vertical: AppConstants.spacingMd,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          ),
          textStyle: AppTypography.labelLarge,
        ),
      ),

      // ==================================================
      // FILLED BUTTONS
      // ==================================================
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          minimumSize: const Size(0, AppConstants.buttonHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          ),
          textStyle: AppTypography.labelLarge,
        ),
      ),

      // ==================================================
      // OUTLINED BUTTONS
      // ==================================================
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          minimumSize: const Size(0, AppConstants.buttonHeight),
          side: BorderSide(color: primaryColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          ),
          textStyle: AppTypography.labelLarge,
        ),
      ),

      // ==================================================
      // TEXT BUTTONS
      // ==================================================
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
          textStyle: AppTypography.labelLarge,
        ),
      ),

      // ==================================================
      // TEXT INPUT FIELDS
      // ==================================================
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingMd,
          vertical: AppConstants.spacingMd,
        ),
        hintStyle: AppTypography.bodyMedium.copyWith(color: secondaryTextColor),
        labelStyle: AppTypography.bodyMedium.copyWith(
          color: secondaryTextColor,
        ),
        prefixIconColor: secondaryTextColor,
        suffixIconColor: secondaryTextColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          borderSide: BorderSide(color: primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
      ),

      // ==================================================
      // BOTTOM NAVIGATION
      // ==================================================
      navigationBarTheme: NavigationBarThemeData(
        height: AppConstants.bottomNavHeight,
        elevation: 0,
        backgroundColor: surfaceColor,
        indicatorColor: isDark ? AppColors.darkPurple : AppColors.lightPurple,
      ),

      // ==================================================
      // FLOATING ACTION BUTTON
      // ==================================================
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusLg),
        ),
      ),

      // ==================================================
      // ICONS
      // ==================================================
      iconTheme: IconThemeData(color: textColor, size: AppConstants.iconMd),

      // ==================================================
      // DIVIDERS
      // ==================================================
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),

      // ==================================================
      // LIST TILES
      // ==================================================
      listTileTheme: ListTileThemeData(
        iconColor: secondaryTextColor,
        textColor: textColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppConstants.spacingMd,
          vertical: AppConstants.spacingXs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusMd),
        ),
      ),
    );
  }
}
