import 'package:material_ui/material_ui.dart';

/// Centralized colour palette for PROJECT SENTRY.
class AppColors{
    AppColors._();

    // ============================================
    // Brand Colours
    // ============================================

    static const Color primary = Color(0xFF6D28D9);
    static const Color secondary = Color(0xFF8B5CF6);
    static const Color darkPurple = Color(0xFF2E1065);
    static const Color lightPurple = Color(0xFFEDE9FE);

    // ==================================================
    // LIGHT THEME
    // ==================================================

    static const Color background = Color(0xFFF8F7FC);
    static const Color surface = Color(0xFFFFFFFF);
    static const Color textPrimary = Color(0xFF161625);
    static const Color textSecondary = Color(0xFF6B7280);
    static const Color border = Color(0xFFE5E7EB);

    // ==================================================
    // DARK THEME
    // ==================================================

    static const Color darkBackground = Color(0xFF121019);
    static const Color darkSurface = Color(0xFF201C2C);
    static const Color darkText = Color(0xFFF5F3FF);
    static const Color darkTextSecondary = Color(0xFFB8B3C7);
    static const Color darkBorder = Color(0xFF383344);

    // ==================================================
    // SECURITY STATUS
    // ==================================================

    static const Color success = Color(0xFF22C55E);
    static const Color caution = Color(0xFFF59E0B);
    static const Color danger = Color(0xFFDC2626);

    static const Color successBackground = Color(0xFFDCFCE7);
    static const Color cautionBackground = Color(0xFFFEF3C7);
    static const Color dangerBackground = Color(0xFFFEE2E2);

    static const Color successText = Color(0xFF166534);
    static const Color cautionText = Color(0xFF92400E);
    static const Color dangerText = Color(0xFF991B1B);

    // ==================================================
    // MESSAGING
    // ==================================================

    static const Color outgoingBubble = primary;
    static const Color outgoingBubbleText = Colors.white;

    static const Color incomingBubble = Color(0xFFEEEDF5);
    static const Color darkIncomingBubble = Color(0xFF302B40);

    static const Color unreadBadge = primary;
    static const Color onlineIndicator = success;

    // ==================================================
    // COMMON
    // ==================================================

    static const Color white = Colors.white;
    static const Color black = Colors.black;
    static const Color transparent = Colors.transparent;
}