import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';

import 'navigation/app_routes.dart';
import 'navigation/auth_gate.dart';
import 'navigation/auth_session_boundary.dart';

import 'providers/auth_controller.dart';
import 'providers/auth_scope.dart';
import 'providers/preferences_controller.dart';

import 'services/auth_service.dart';

import 'screens/auth/splash_screen.dart';

import 'firebase_options.dart';

// ==========================================
// APPLICATION ENTRY POINT
// ==========================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    debugPrint('[Firebase] Initialisation successful.');

    runApp(MyApp(authService: FirebaseAuthService()));
  } catch (error, stackTrace) {
    debugPrint('[Firebase] Initialisation failed: $error');

    debugPrintStack(stackTrace: stackTrace);

    runApp(const FirebaseStartupErrorApp());
  }
}

// ==========================================
// MAIN APPLICATION
// ==========================================

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.authService});

  final AuthService? authService;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final PreferencesController _preferencesController;

  late final AuthController? _authController;

  // ========================================
  // CONTROLLER INITIALISATION
  // ========================================

  @override
  void initState() {
    super.initState();

    _preferencesController = PreferencesController();

    final authService = widget.authService;

    _authController = authService == null
        ? null
        : AuthController(service: authService);
  }

  // ========================================
  // CONTROLLER DISPOSAL
  // ========================================

  @override
  void dispose() {
    _authController?.dispose();

    _preferencesController.dispose();

    super.dispose();
  }

  // ========================================
  // APPLICATION CONFIGURATION
  // ========================================

  Widget _buildMaterialApp() {
    final hasAuthService = _authController != null;

    return ListenableBuilder(
      listenable: _preferencesController,

      builder: (context, child) {
        return MaterialApp(
          title: AppConstants.appName,

          debugShowCheckedModeBanner: false,

          theme: AppTheme.light,

          darkTheme: AppTheme.dark,

          themeMode: _preferencesController.themeMode,

          home: hasAuthService ? const AuthGate() : const SplashScreen(),

          routes: hasAuthService
              ? AppRoutes.authenticatedRoutes
              : AppRoutes.routes,
        );
      },
    );
  }

  // ========================================
  // ROOT APPLICATION WIDGET TREE
  // ========================================

  @override
  Widget build(BuildContext context) {
    final authController = _authController;

    final application = _buildMaterialApp();

    return PreferencesScope(
      controller: _preferencesController,

      child: authController == null
          ? application
          : AuthScope(
              controller: authController,

              child: AuthSessionBoundary(
                controller: authController,

                child: application,
              ),
            ),
    );
  }
}

// ==========================================
// FIREBASE STARTUP ERROR APPLICATION
// ==========================================

class FirebaseStartupErrorApp extends StatelessWidget {
  const FirebaseStartupErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,

      debugShowCheckedModeBanner: false,

      theme: AppTheme.light,

      darkTheme: AppTheme.dark,

      themeMode: ThemeMode.system,

      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppConstants.screenPadding),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  const Icon(Icons.cloud_off_outlined, size: 72),

                  const SizedBox(height: AppConstants.spacingLg),

                  Text(
                    'Unable to start application',

                    textAlign: TextAlign.center,

                    style: Theme.of(context).textTheme.headlineSmall,
                  ),

                  const SizedBox(height: AppConstants.spacingMd),

                  const Text(
                    'The application could not '
                    'initialise its backend services. '
                    'Please restart the application '
                    'and try again.',

                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
