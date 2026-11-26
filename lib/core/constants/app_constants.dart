/// Shared application constants for PROJECT SENTRY.
class AppConstants {
  AppConstants._();

  // ==================================================
  // APPLICATION INFORMATION
  // ==================================================

  static const String appName = 'PROJECT SENTRY';
  static const String appVersion = '1.0.0';

  static const String appTagline = 'A safer messaging experience.';

  static const String appDescription =
      'An Android messaging application prototype '
      'with recipient-focused account takeover '
      'security warnings.';

  // ==================================================
  // SPACING
  // ==================================================

  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;
  static const double spacingXxl = 48.0;

  static const double screenPadding = 20.0;
  static const double cardPadding = 16.0;

  // ==================================================
  // BORDER RADIUS
  // ==================================================

  static const double radiusSm = 8.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double radiusXl = 24.0;
  static const double radiusCircular = 999.0;

  // ==================================================
  // COMPONENT SIZES
  // ==================================================

  static const double buttonHeight = 52.0;
  static const double inputHeight = 56.0;
  static const double bottomNavHeight = 72.0;

  static const double iconSm = 16.0;
  static const double iconMd = 24.0;
  static const double iconLg = 32.0;

  static const double avatarSm = 32.0;
  static const double avatarMd = 48.0;
  static const double avatarLg = 64.0;
  static const double avatarXl = 96.0;

  static const double minimumTouchTarget = 48.0;

  // ==================================================
  // ANIMATIONS
  // ==================================================

  static const Duration animationFast = Duration(milliseconds: 150);

  static const Duration animationNormal = Duration(milliseconds: 250);

  static const Duration animationSlow = Duration(milliseconds: 400);

  static const Duration splashDuration = Duration(seconds: 2);
}
