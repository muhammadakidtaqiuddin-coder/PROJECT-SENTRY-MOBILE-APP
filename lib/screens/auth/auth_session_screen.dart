import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../models/auth_result.dart';
import '../../providers/auth_scope.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/sentry_logo.dart';

// ==========================================
// AUTHENTICATION LOADING SCREEN
// ==========================================

class AuthSessionLoadingScreen extends StatelessWidget {
  const AuthSessionLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              SentryLogo(size: 96, showTagline: true),

              SizedBox(height: AppConstants.spacingXl),

              CircularProgressIndicator(),

              SizedBox(height: AppConstants.spacingMd),

              Text('Checking authentication session...'),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// AUTHENTICATION UNAVAILABLE SCREEN
// ==========================================

class AuthSessionErrorScreen extends StatelessWidget {
  const AuthSessionErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.screenPadding),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 72,
                  color: Theme.of(context).colorScheme.error,
                ),

                const SizedBox(height: AppConstants.spacingLg),

                Text(
                  'Authentication unavailable',

                  textAlign: TextAlign.center,

                  style: Theme.of(context).textTheme.headlineSmall,
                ),

                const SizedBox(height: AppConstants.spacingMd),

                const Text(
                  'The application could not '
                  'determine your authentication '
                  'session. Please restart the '
                  'application and try again.',

                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// TEMPORARY AUTHENTICATED SESSION SCREEN
// ==========================================

class AuthenticatedSessionScreen extends StatelessWidget {
  const AuthenticatedSessionScreen({super.key, required this.user});

  final AuthUser user;

  Future<void> _signOut(BuildContext context) async {
    final controller = AuthScope.read(context);

    final result = await controller.signOut();

    if (!context.mounted) {
      return;
    }

    if (result.isFailure) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message ?? 'Unable to sign out.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AuthScope.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Authenticated session')),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.screenPadding),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                const Icon(Icons.verified_user_outlined, size: 72),

                const SizedBox(height: AppConstants.spacingLg),

                Text(
                  'Authentication successful',

                  textAlign: TextAlign.center,

                  style: Theme.of(context).textTheme.headlineSmall,
                ),

                const SizedBox(height: AppConstants.spacingMd),

                Text(
                  user.email ?? 'Authenticated user',

                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: AppConstants.spacingMd),

                const Text(
                  'Your Firebase session is active. '
                  'Connected messaging is not yet '
                  'available in this development build.',

                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: AppConstants.spacingXl),

                CustomButton(
                  label: 'Log Out',

                  type: CustomButtonType.destructive,

                  isLoading: controller.isLoading,

                  onPressed: controller.isLoading
                      ? null
                      : () => _signOut(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
