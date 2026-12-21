import 'package:material_ui/material_ui.dart';

import '../../providers/auth_scope.dart';
import '../../providers/user_profile_scope.dart';

class ProfileUnavailableScreen extends StatefulWidget {
  const ProfileUnavailableScreen({super.key});

  @override
  State<ProfileUnavailableScreen> createState() =>
      _ProfileUnavailableScreenState();
}

class _ProfileUnavailableScreenState extends State<ProfileUnavailableScreen> {
  bool _isSigningOut = false;

  String? _logoutError;

  // ========================================
  // RETRY PROFILE RETRIEVAL
  // ========================================

  Future<void> _retry() async {
    final profileController = UserProfileScope.read(context);

    final authController = AuthScope.read(context);

    if (profileController.isLoading ||
        authController.isLoading ||
        _isSigningOut) {
      return;
    }

    setState(() {
      _logoutError = null;
    });

    await profileController.refreshProfile();
  }

  // ========================================
  // LOGOUT
  // ========================================

  Future<void> _signOut() async {
    final authController = AuthScope.read(context);

    final profileController = UserProfileScope.read(context);

    if (_isSigningOut ||
        authController.isLoading ||
        profileController.isLoading) {
      return;
    }

    setState(() {
      _isSigningOut = true;
      _logoutError = null;
    });

    try {
      final result = await authController.signOut();

      if (!mounted) {
        return;
      }

      if (result.isFailure) {
        setState(() {
          _logoutError =
              result.message ?? 'Unable to log out. Please try again.';
        });
      }
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _logoutError = 'Unable to log out. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSigningOut = false;
        });
      }
    }
  }

  // ========================================
  // USER INTERFACE
  // ========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final colours = theme.colorScheme;

    final profileController = UserProfileScope.of(context);

    final authController = AuthScope.of(context);

    final isBusy =
        _isSigningOut ||
        authController.isLoading ||
        profileController.isLoading;

    final message =
        profileController.errorMessage ??
        'Your profile could not be retrieved. '
            'Please try again.';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.error_outline, size: 80, color: colours.error),

                  const SizedBox(height: 24),

                  Text(
                    'Profile unavailable',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    message,
                    key: const Key('profile_unavailable_message'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),

                  if (_logoutError != null) ...[
                    const SizedBox(height: 16),

                    Text(
                      _logoutError!,
                      key: const Key('profile_unavailable_logout_error'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colours.error),
                    ),
                  ],

                  const SizedBox(height: 32),

                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      key: const Key('profile_unavailable_retry_button'),
                      onPressed: isBusy ? null : _retry,
                      child: const Text('Try Again'),
                    ),
                  ),

                  const SizedBox(height: 12),

                  TextButton(
                    key: const Key('profile_unavailable_logout_button'),
                    onPressed: isBusy ? null : _signOut,
                    child: Text(
                      _isSigningOut ? 'Logging out...' : 'Log Out',
                      style: TextStyle(color: colours.error),
                    ),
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
