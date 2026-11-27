import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../widgets/common/sentry_logo.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();

    _navigationTimer = Timer(AppConstants.splashDuration, _navigateToLogin);
  }

  void _navigateToLogin() {
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.darkPurple,
              Color(0xFF3B1A78),
              AppColors.primary,
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(AppConstants.screenPadding),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight:
                        constraints.maxHeight > AppConstants.screenPadding * 2
                        ? constraints.maxHeight - AppConstants.screenPadding * 2
                        : 0,
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SentryLogo(
                        size: 120,
                        showTitle: true,
                        showTagline: true,
                        whiteText: true,
                      ),

                      SizedBox(height: AppConstants.spacingXxl),

                      SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          color: AppColors.lightPurple,
                          strokeWidth: 2.5,
                        ),
                      ),

                      SizedBox(height: AppConstants.spacingLg),

                      Text(
                        'Messaging prototype',
                        style: TextStyle(
                          color: AppColors.lightPurple,
                          fontSize: 12,
                          letterSpacing: 0.5,
                        ),
                      ),

                      SizedBox(height: AppConstants.spacingSm),

                      Text(
                        'SENTRY integration planned',
                        style: TextStyle(
                          color: AppColors.lightPurple,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
