import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';

import 'navigation/app_routes.dart';
import 'navigation/auth_gate.dart';
import 'navigation/auth_session_boundary.dart';
import 'navigation/profile_session_boundary.dart';

import 'providers/auth_controller.dart';
import 'providers/auth_scope.dart';
import 'providers/preferences_controller.dart';
import 'providers/user_profile_controller.dart';
import 'providers/user_profile_scope.dart';

import 'services/auth_service.dart';
import 'services/contact_service.dart';
import 'providers/contact_controller.dart';
import 'providers/contact_scope.dart';
import 'services/user_profile_service.dart';

import 'screens/auth/splash_screen.dart';

import 'firebase_options.dart';

import 'package:flutter/services.dart';

// ==========================================
// APPLICATION ENTRY POINT
// ==========================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const useEmulators = bool.fromEnvironment(
    'SENTRY_USE_EMULATORS',
    defaultValue: false,
  );

  try {
    final isAcceptanceBuild = appFlavor == 'acceptance';

    if (isAcceptanceBuild != useEmulators) {
      throw StateError('Acceptance flavour and emulator flag must match.');
    }

    if (useEmulators && !kDebugMode) {
      throw StateError('Firebase emulator mode is restricted to debug builds.');
    }

    if (useEmulators) {
      final app = await Firebase.initializeApp();

      if (app.options.projectId != 'demo-project-sentry') {
        throw StateError('Unexpected Firebase project for acceptance testing.');
      }

      await FirebaseAuth.instance.useAuthEmulator(
        '127.0.0.1',
        9099,
        automaticHostMapping: false,
      );

      final firestore = FirebaseFirestore.instance;

      firestore.useFirestoreEmulator(
        '127.0.0.1',
        8080,
        automaticHostMapping: false,
      );

      firestore.settings = const Settings(persistenceEnabled: false);

      debugPrint('[Firebase] EMULATOR MODE ACTIVE.');
      debugPrint('[Firebase] Project: ${app.options.projectId}');
      debugPrint('[Firebase] Auth: 127.0.0.1:9099');
      debugPrint('[Firebase] Firestore: 127.0.0.1:8080');
    } else {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      debugPrint('[Firebase] Standard Firebase mode active.');
    }

    debugPrint('[Firebase] Initialisation successful.');

    runApp(
      MyApp(
        authService: FirebaseAuthService(),
        profileService: FirebaseUserProfileService(),
        contactService: FirebaseContactService(),
      ),
    );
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
  const MyApp({
    super.key,
    this.authService,
    this.profileService,
    this.contactService,
  }) : assert(
         profileService == null || authService != null,
         'Profile service requires an authentication service.',
       );

  final ContactService? contactService;
  final AuthService? authService;

  final UserProfileService? profileService;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ContactController? _contacts;
  void _syncContacts() {
    final auth = _authController;
    _contacts?.activate(
      auth?.isAuthenticated == true ? auth?.currentUser?.uid : null,
    );
  }

  late final PreferencesController _preferencesController;

  late final AuthController? _authController;

  late final UserProfileController? _profileController;

  // ========================================
  // CONTROLLER INITIALISATION
  // ========================================

  @override
  void initState() {
    super.initState();

    _preferencesController = PreferencesController();

    final authService = widget.authService;

    final profileService = widget.profileService;

    _authController = authService == null
        ? null
        : AuthController(service: authService);

    _profileController = authService == null || profileService == null
        ? null
        : UserProfileController(service: profileService);
    final contacts = widget.contactService;
    if (contacts != null && _authController != null) {
      _contacts = ContactController(contacts);
      _authController.addListener(_syncContacts);
      _syncContacts();
    }
  }

  // ========================================
  // CONTROLLER DISPOSAL
  // ========================================

  @override
  void dispose() {
    _authController?.removeListener(_syncContacts);
    _contacts?.dispose();
    _profileController?.dispose();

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
  // AUTHENTICATION AND PROFILE SCOPES
  // ========================================

  Widget _buildSessionTree(Widget application) {
    final authController = _authController;

    final profileController = _profileController;

    // Preserve compatibility with existing
    // UI-only tests.
    if (authController == null) {
      return application;
    }

    final authenticatedApplication = AuthSessionBoundary(
      controller: authController,
      child: application,
    );

    // Preserve compatibility with existing
    // authentication-only tests.
    if (profileController == null) {
      return AuthScope(
        controller: authController,
        child: authenticatedApplication,
      );
    }

    // Full authentication and profile integration.
    return AuthScope(
      controller: authController,

      child: UserProfileScope(
        controller: profileController,

        child: ProfileSessionBoundary(
          authController: authController,

          profileController: profileController,

          child: authenticatedApplication,
        ),
      ),
    );
  }

  // ========================================
  // ROOT APPLICATION WIDGET TREE
  // ========================================

  @override
  Widget build(BuildContext context) {
    final contacts = _contacts;
    final application = contacts == null
        ? _buildMaterialApp()
        : ContactScope(controller: contacts, child: _buildMaterialApp());

    return PreferencesScope(
      controller: _preferencesController,

      child: _buildSessionTree(application),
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
