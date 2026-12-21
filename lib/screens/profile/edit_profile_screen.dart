import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

import '../../models/user_profile.dart';

import '../../providers/auth_scope.dart';
import '../../providers/user_profile_scope.dart';

import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.uid});

  final String uid;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _displayNameController = TextEditingController();

  bool _initialised = false;

  bool _isSubmitting = false;

  String? _submissionError;

  // ==========================================
  // INITIAL PROFILE VALUES
  // ==========================================

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_initialised) {
      return;
    }

    final authController = AuthScope.of(context);

    final profileController = UserProfileScope.of(context);

    final profile = profileController.profile;

    if (authController.isAuthenticated &&
        authController.currentUser?.uid == widget.uid &&
        profileController.activeUid == widget.uid &&
        profileController.hasProfile &&
        profile != null &&
        profile.uid == widget.uid) {
      _displayNameController.text = profile.displayName;

      _initialised = true;
    }
  }

  // ==========================================
  // VALIDATION
  // ==========================================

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

  // ==========================================
  // SAVE PROFILE
  // ==========================================

  Future<void> _saveProfile() async {
    final authController = AuthScope.read(context);

    final profileController = UserProfileScope.read(context);

    final profile = profileController.profile;

    if (_isSubmitting ||
        authController.isLoading ||
        profileController.isLoading ||
        !authController.isAuthenticated ||
        authController.currentUser?.uid != widget.uid ||
        profileController.activeUid != widget.uid ||
        !profileController.hasProfile ||
        profile == null ||
        profile.uid != widget.uid) {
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

    final updatedName = _displayNameController.text.trim();

    // Avoid unnecessary Firestore writes.
    if (updatedName == profile.displayName) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    bool saved = false;

    try {
      final result = await profileController.updateProfile(
        displayName: updatedName,
      );

      if (!mounted) {
        return;
      }

      final currentAuth = AuthScope.read(context);

      final currentProfile = UserProfileScope.read(context);

      if (!currentAuth.isAuthenticated ||
          currentAuth.currentUser?.uid != widget.uid ||
          currentProfile.activeUid != widget.uid) {
        return;
      }

      if (result.isSuccess &&
          result.profile?.uid == widget.uid &&
          currentProfile.hasProfile) {
        saved = true;
      } else {
        setState(() {
          _submissionError =
              result.message ??
              'Unable to update your profile. '
                  'Please try again.';
        });
      }
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _submissionError =
            'Unable to update your profile. '
            'Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }

    if (saved && mounted) {
      // Allow PopScope to rebuild before navigating.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }

        final auth = AuthScope.read(context);

        final controller = UserProfileScope.read(context);

        if (!auth.isAuthenticated ||
            auth.currentUser?.uid != widget.uid ||
            controller.activeUid != widget.uid ||
            !controller.hasProfile ||
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully.')),
        );

        Navigator.of(context).pop();
      });
    }
  }

  // ==========================================
  // CANCEL EDITING
  // ==========================================

  void _cancelEditing() {
    final controller = UserProfileScope.read(context);

    if (_isSubmitting || controller.isLoading) {
      return;
    }

    Navigator.of(context).maybePop();
  }

  // ==========================================
  // RESOURCE CLEANUP
  // ==========================================

  @override
  void dispose() {
    _displayNameController.dispose();

    super.dispose();
  }

  // ==========================================
  // USER INTERFACE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final authController = AuthScope.of(context);

    final profileController = UserProfileScope.of(context);

    final user = authController.currentUser;

    final profile = profileController.profile;

    final validSession =
        authController.isAuthenticated &&
        user?.uid == widget.uid &&
        profileController.activeUid == widget.uid &&
        profileController.hasProfile &&
        profile != null &&
        profile.uid == widget.uid;

    if (!validSession) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Profile')),
        body: const SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Your profile is unavailable. '
                'Return to your account and try again.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    final isBusy =
        _isSubmitting ||
        profileController.isLoading ||
        authController.isLoading;

    final hasChanges =
        _displayNameController.text.trim() != profile.displayName;

    final canSave = _initialised && hasChanges && !isBusy;

    return PopScope(
      canPop: !isBusy,

      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit Profile'),
          automaticallyImplyLeading: !isBusy,
        ),

        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppConstants.screenPadding),

              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),

                child: Form(
                  key: _formKey,

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,

                    children: [
                      Icon(
                        Icons.manage_accounts_outlined,
                        size: 72,
                        color: theme.colorScheme.primary,
                      ),

                      const SizedBox(height: AppConstants.spacingLg),

                      Text(
                        'Update your profile',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: AppConstants.spacingMd),

                      const Text(
                        'Choose a display name that '
                        'other users can recognise.',
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: AppConstants.spacingXl),

                      CustomTextField(
                        key: const Key('edit_profile_display_name'),

                        controller: _displayNameController,

                        label: 'Display name',

                        helperText: 'Between 2 and 50 characters',

                        prefixIcon: Icons.person_outline,

                        enabled: !isBusy,

                        textInputAction: TextInputAction.done,

                        validator: _validateDisplayName,

                        onChanged: (_) {
                          setState(() {
                            _submissionError = null;
                          });

                          if (profileController.errorMessage != null) {
                            profileController.clearError();
                          }
                        },

                        onSubmitted: (_) {
                          if (canSave) {
                            _saveProfile();
                          }
                        },
                      ),

                      const SizedBox(height: AppConstants.spacingLg),

                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          prefixIcon: Icon(Icons.email_outlined),
                          suffixIcon: Icon(Icons.lock_outline),
                          border: OutlineInputBorder(),
                        ),

                        child: Text(
                          user?.email ?? 'Email unavailable',
                          key: const Key('edit_profile_email_value'),
                        ),
                      ),

                      const SizedBox(height: AppConstants.spacingSm),

                      Text(
                        'Your email address cannot be '
                        'modified here.',
                        style: theme.textTheme.bodySmall,
                      ),

                      if (_submissionError != null) ...[
                        const SizedBox(height: AppConstants.spacingLg),

                        Container(
                          key: const Key('edit_profile_error_message'),

                          padding: const EdgeInsets.all(16),

                          decoration: BoxDecoration(
                            color: theme.colorScheme.errorContainer,

                            borderRadius: BorderRadius.circular(12),
                          ),

                          child: Text(
                            _submissionError!,
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: AppConstants.spacingXl),

                      CustomButton(
                        key: const Key('edit_profile_save_button'),

                        label: 'Save Changes',

                        icon: Icons.save_outlined,

                        isLoading: _isSubmitting,

                        loadingLabel: 'Saving...',

                        onPressed: canSave ? _saveProfile : null,
                      ),

                      const SizedBox(height: AppConstants.spacingMd),

                      CustomButton(
                        key: const Key('edit_profile_cancel_button'),

                        label: 'Cancel',

                        type: CustomButtonType.text,

                        onPressed: isBusy ? null : _cancelEditing,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
