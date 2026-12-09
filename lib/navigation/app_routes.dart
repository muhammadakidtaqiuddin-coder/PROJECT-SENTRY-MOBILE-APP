import 'package:material_ui/material_ui.dart';

import '../screens/auth/splash_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/forgot_password_screen.dart';

import 'auth_gate.dart';
import 'main_navigation.dart';

class AppRoutes {
  AppRoutes._();

  // ========================================
  // ROUTE IDENTIFIERS
  // ========================================

  static const String splash = '/splash';

  static const String login = '/login';

  static const String register = '/register';

  static const String forgotPassword = '/forgot-password';

  static const String home = '/home';

  // ========================================
  // LEGACY MOCK UI ROUTES
  // ========================================
  //
  // Retained for isolated UI regression tests.
  // These routes are not used by the
  // Firebase-enabled production entry point.
  //

  static final Map<String, WidgetBuilder> routes = {
    splash: (_) => const SplashScreen(),

    login: (_) => const LoginScreen(),

    register: (_) => const RegisterScreen(),

    forgotPassword: (_) => const ForgotPasswordScreen(),

    home: (_) => const MainNavigation(),
  };

  // ========================================
  // FIREBASE SESSION-AWARE ROUTES
  // ========================================

  static final Map<String, WidgetBuilder> authenticatedRoutes = {
    splash: (_) => const AuthGate(),

    login: (_) => const AuthGate(),

    register: (_) => const AuthGate(unauthenticatedPage: RegisterScreen()),

    forgotPassword: (_) =>
        const AuthGate(unauthenticatedPage: ForgotPasswordScreen()),

    home: (_) => const AuthGate(),
  };
}
