import 'package:material_ui/material_ui.dart';

import '../../models/user_profile.dart';
import '../../providers/auth_scope.dart';
import '../../providers/user_profile_scope.dart';

/// Allows an authenticated user to create their
/// PROJECT SENTRY application profile.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  // ========================================
  // FORM STATE
  // ========================================

  final _formKey = GlobalKey<FormState>();

  final _displayNameController = TextEditingController();

  bool _isSubmitting = false;

  bool _isSigningOut = false;

  String? _submissionError;

  // ========================================
  // DISPLAY NAME VALIDATION
  // ========================================

  String? _validateDisplayName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Please enter your display name.';
    }

    if (!UserProfile.isValidDisplayName(name)) {
      return 'Display name must contain between '
          '2 and 50 characters.';
    }

    return null;
  }

  // ========================================
  // PROFILE CREATION
  // ========================================

  Future<void> _submitProfile() async {
    final profileController = UserProfileScope.read(context);

    final authController = AuthScope.read(context);

    if (_isSubmitting ||
        _isSigningOut ||
        profileController.isLoading ||
        authController.isLoading ||
        !profileController.requiresProfileSetup) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _submissionError = null;
    });

    profileController.clearError();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final result = await profileController.createProfile(
        displayName: _displayNameController.text.trim(),
      );

      if (!mounted) {
        return;
      }

      if (result.errorCode == 'already-exists') {
        // A previous request may have created the profile.
        // Retrieve it instead of attempting to overwrite it.
        await profileController.refreshProfile();

        if (!mounted) {
          return;
        }

        if (profileController.hasProfile) {
          return;
        }
      }

      if (result.isFailure) {
        setState(() {
          _submissionError =
              result.message ??
              'Unable to create your profile. '
                  'Please try again.';
        });
      }

      // Navigation is intentionally not performed here.
      // AuthGate will react to the available profile
      // state during Phase 3.4.6.
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _submissionError =
            'Unable to create your profile. '
            'Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  // ========================================
  // PROFILE RECOVERY
  // ========================================

  Future<void> _refreshProfile() async {
    final controller = UserProfileScope.read(context);
    final authController = AuthScope.read(context);

    if (_isSubmitting ||
        _isSigningOut ||
        controller.isLoading ||
        authController.isLoading) {
      return;
    }

    setState(() {
      _submissionError = null;
    });

    await controller.refreshProfile();
  }

  // ========================================
  // LOGOUT
  // ========================================

  Future<void> _signOut() async {
    final authController = AuthScope.read(context);

    final profileController = UserProfileScope.read(context);

    if (_isSubmitting ||
        _isSigningOut ||
        authController.isLoading ||
        profileController.isLoading) {
      return;
    }

    setState(() {
      _isSigningOut = true;
      _submissionError = null;
    });

    try {
      final result = await authController.signOut();

      if (!mounted) {
        return;
      }

      if (result.isFailure) {
        setState(() {
          _submissionError =
              result.message ?? 'Unable to log out. Please try again.';
        });
      }

      // Successful logout navigation will be handled
      // by the existing authentication session boundary.
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _submissionError = 'Unable to log out. Please try again.';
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
  // ERROR DISPLAY
  // ========================================

  Widget _buildErrorMessage(BuildContext context, String message) {
    final colours = Theme.of(context).colorScheme;

    return Container(
      key: const Key('profile_setup_error_message'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colours.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: colours.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: colours.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // RESOURCE DISPOSAL
  // ========================================

  @override
  void dispose() {
    _displayNameController.dispose();

    super.dispose();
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
        _isSubmitting ||
        _isSigningOut ||
        profileController.isLoading ||
        authController.isLoading;

    final hasProfile = profileController.hasProfile;

    final canCreateProfile = !isBusy && profileController.requiresProfileSetup;

    final errorMessage = _submissionError ?? profileController.errorMessage;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ==========================
                    // APPLICATION BRANDING
                    // ==========================

                    Text(
                      'PROJECT SENTRY',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colours.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 32),

                    Center(
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: colours.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.person_outline,
                          size: 48,
                          color: colours.onPrimaryContainer,
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ==========================
                    // SCREEN HEADING
                    // ==========================
                    Text(
                      'Set up your profile',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      'Choose a display name that other '
                      'users can recognise.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colours.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 32),

                    // ==========================
                    // DISPLAY NAME FIELD
                    // ==========================
                    TextFormField(
                      key: const Key('profile_setup_display_name'),
                      controller: _displayNameController,
                      enabled: canCreateProfile,
                      validator: _validateDisplayName,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Display name',
                        hintText: 'Enter your display name',
                        helperText: 'Between 2 and 50 characters',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      onFieldSubmitted: (_) {
                        if (canCreateProfile) {
                          _submitProfile();
                        }
                      },
                      onChanged: (_) {
                        if (_submissionError != null) {
                          setState(() {
                            _submissionError = null;
                          });
                        }

                        if (profileController.errorMessage != null) {
                          profileController.clearError();
                        }
                      },
                    ),

                    const SizedBox(height: 16),

                    // ==========================
                    // ERROR MESSAGE
                    // ==========================
                    if (errorMessage != null) ...[
                      _buildErrorMessage(context, errorMessage),
                      const SizedBox(height: 16),
                    ],

                    // ==========================
                    // CREATE PROFILE BUTTON
                    // ==========================
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        key: const Key('profile_setup_submit_button'),
                        onPressed: canCreateProfile ? _submitProfile : null,
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                hasProfile
                                    ? 'Profile Created'
                                    : 'Create Profile',
                              ),
                      ),
                    ),

                    // ==========================
                    // SUCCESS CONFIRMATION
                    // ==========================
                    if (hasProfile) ...[
                      const SizedBox(height: 16),
                      Text(
                        'Your profile has been created.',
                        key: const Key('profile_setup_success_message'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colours.primary),
                      ),
                    ],

                    const SizedBox(height: 8),

                    // ==========================
                    // PROFILE STATUS RECOVERY
                    // ==========================
                    if (!hasProfile)
                      TextButton(
                        key: const Key('profile_setup_refresh_button'),
                        onPressed: isBusy ? null : _refreshProfile,
                        child: const Text('Check profile status'),
                      ),

                    const SizedBox(height: 16),

                    // ==========================
                    // PRIVACY INFORMATION
                    // ==========================
                    Text(
                      'Your display name is used to identify '
                      'you within PROJECT SENTRY. You do not '
                      'need to use your legal name.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colours.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 24),

                    const Divider(),

                    const SizedBox(height: 8),

                    // ==========================
                    // LOGOUT BUTTON
                    // ==========================
                    TextButton(
                      key: const Key('profile_setup_logout_button'),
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
      ),
    );
  }
}
