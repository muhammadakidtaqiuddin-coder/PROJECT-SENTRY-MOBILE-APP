import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';

import 'navigation/app_routes.dart';

import 'providers/preferences_controller.dart';

import 'screens/auth/splash_screen.dart';

import 'firebase_options.dart';

import 'package:flutter/foundation.dart';

// ==========================================
// APPLICATION ENTRY POINT
// ==========================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const simulateFirebaseFailure = bool.fromEnvironment(
    'SIMULATE_FIREBASE_FAILURE',
    defaultValue: false,
  );

  try {
    // Debug-only startup failure simulation.
    if (kDebugMode && simulateFirebaseFailure) {
      throw StateError('Simulated Firebase initialisation failure.');
    }

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    debugPrint('[Firebase] Initialisation successful.');

    runApp(const MyApp());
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
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final PreferencesController _preferencesController;

  @override
  void initState() {
    super.initState();

    _preferencesController = PreferencesController();
  }

  @override
  void dispose() {
    _preferencesController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PreferencesScope(
      controller: _preferencesController,

      child: ListenableBuilder(
        listenable: _preferencesController,

        builder: (context, child) {
          return MaterialApp(
            title: AppConstants.appName,

            debugShowCheckedModeBanner: false,

            theme: AppTheme.light,

            darkTheme: AppTheme.dark,

            themeMode: _preferencesController.themeMode,

            home: const SplashScreen(),

            routes: AppRoutes.routes,
          );
        },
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
