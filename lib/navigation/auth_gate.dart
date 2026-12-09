import 'package:material_ui/material_ui.dart';

import '../models/auth_result.dart';

import '../providers/auth_scope.dart';

import '../screens/auth/auth_session_screen.dart';
import '../screens/auth/login_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, this.unauthenticatedPage = const LoginScreen()});

  final Widget unauthenticatedPage;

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

        return AuthenticatedSessionScreen(key: ValueKey(user.uid), user: user);

      // ====================================
      // SESSION UNAVAILABLE
      // ====================================

      case AuthSessionStatus.unavailable:
        return const AuthSessionErrorScreen();
    }
  }
}
