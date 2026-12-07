import 'package:material_ui/material_ui.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';

import 'navigation/app_routes.dart';

import 'providers/preferences_controller.dart';

import 'screens/auth/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const MyApp());
}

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
