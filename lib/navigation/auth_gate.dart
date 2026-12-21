import 'package:material_ui/material_ui.dart';

import '../models/auth_result.dart';

import '../providers/auth_scope.dart';
import '../providers/user_profile_controller.dart';
import '../providers/user_profile_scope.dart';

import '../screens/auth/auth_session_screen.dart';
import '../screens/auth/login_screen.dart';

import '../screens/profile/profile_setup_screen.dart';
import '../screens/profile/profile_loading_screen.dart';
import '../screens/profile/profile_unavailable_screen.dart';

// ==========================================
// AUTHENTICATION AND PROFILE GATE
// ==========================================

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, this.unauthenticatedPage = const LoginScreen()});

  final Widget unauthenticatedPage;

  // ========================================
  // AUTHENTICATED PROFILE ROUTING
  // ========================================

  Widget _buildAuthenticatedSession(BuildContext context, AuthUser user) {
    final profileController = UserProfileScope.maybeOf(context);

    // Preserve compatibility with existing
    // authentication-only configurations.
    if (profileController == null) {
      return AuthenticatedSessionScreen(key: ValueKey(user.uid), user: user);
    }

    // Never expose a profile belonging to
    // a previous authenticated account.
    if (profileController.activeUid != user.uid) {
      return const ProfileLoadingScreen();
    }

    switch (profileController.status) {
      // ====================================
      // PROFILE SESSION NOT ACTIVATED
      // ====================================

      case UserProfileStatus.inactive:
        return const ProfileLoadingScreen();

      // ====================================
      // PROFILE RETRIEVAL IN PROGRESS
      // ====================================

      case UserProfileStatus.loading:
        return const ProfileLoadingScreen();

      // ====================================
      // FIRST-TIME PROFILE SETUP
      // ====================================

      case UserProfileStatus.missing:
        return ProfileSetupScreen(key: ValueKey('profile-setup-${user.uid}'));

      // ====================================
      // EXISTING USER PROFILE
      // ====================================

      case UserProfileStatus.available:
        final profile = profileController.profile;

        // Defensive validation of the
        // authenticated user's profile.
        if (profile == null || profile.uid != user.uid) {
          return const ProfileUnavailableScreen();
        }

        return AuthenticatedSessionScreen(key: ValueKey(user.uid), user: user);

      // ====================================
      // PROFILE RETRIEVAL FAILURE
      // ====================================

      case UserProfileStatus.unavailable:
        return ProfileUnavailableScreen(
          key: ValueKey('profile-error-${user.uid}'),
        );
    }
  }

  // ========================================
  // AUTHENTICATION ROUTING
  // ========================================

  @override
  Widget build(BuildContext context) {
    final controller = AuthScope.of(context);

    switch (controller.sessionStatus) {
      // ====================================
      // INITIALISING SESSION
      // ====================================

      case AuthSessionStatus.initialising:
        return const AuthSessionLoadingScreen();

      // ====================================
      // NO AUTHENTICATED SESSION
      // ====================================

      case AuthSessionStatus.unauthenticated:
        return unauthenticatedPage;

      // ====================================
      // AUTHENTICATED SESSION
      // ====================================

      case AuthSessionStatus.authenticated:
        final user = controller.currentUser;

        if (user == null) {
          return const AuthSessionErrorScreen();
        }

        return _buildAuthenticatedSession(context, user);

      // ====================================
      // SESSION UNAVAILABLE
      // ====================================

      case AuthSessionStatus.unavailable:
        return const AuthSessionErrorScreen();
    }
  }
}
