import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/validators.dart';

import '../../navigation/app_routes.dart';

import '../../providers/auth_scope.dart';

import '../../widgets/common/sentry_logo.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();

  final _emailController = TextEditingController();

  final _passwordController = TextEditingController();

  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;

  String? _errorMessage;

  // ========================================
  // ACCOUNT REGISTRATION
  // ========================================

  Future<void> _register() async {
    final authController = AuthScope.maybeOf(context);

    if (_isLoading || (authController?.isLoading ?? false)) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // ======================================
    // LEGACY MOCK REGISTRATION
    // ======================================

    if (authController == null) {
      await _performMockRegistration();
      return;
    }

    // ======================================
    // FIREBASE ACCOUNT REGISTRATION
    // ======================================

    final result = await authController.register(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) {
      return;
    }

    _passwordController.clear();
    _confirmPasswordController.clear();

    setState(() {
      _isLoading = false;

      if (result.isFailure) {
        _errorMessage =
            result.message ?? 'Unable to create account. Please try again.';
      }
    });

    // Successful Firebase account creation
    // automatically establishes a session.
    //
    // AuthGate observes that session and
    // displays the authenticated interface.
  }

  // ========================================
  // LEGACY MOCK REGISTRATION
  // ========================================

  Future<void> _performMockRegistration() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));

    if (!mounted) {
      return;
    }

    _passwordController.clear();
    _confirmPasswordController.clear();

    setState(() {
      _isLoading = false;
    });

    await showDialog<void>(
      context: context,

      barrierDismissible: false,

      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.check_circle_outline, size: 48),

          title: const Text('Registration preview'),

          content: const Text(
            'Your form passed validation. '
            'No real account has been created because '
            'Firebase Authentication is not connected yet.',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },

              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    if (!mounted) {
      return;
    }

    Navigator.of(context).pop();
  }

  // ========================================
  // LOGIN NAVIGATION
  // ========================================

  void _openLogin() {
    final navigator = Navigator.of(context);

    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacementNamed(AppRoutes.login);
    }
  }

  // ========================================
  // ERROR MESSAGE
  // ========================================

  Widget _buildErrorMessage(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      key: const Key('registration_error_message'),

      padding: const EdgeInsets.all(AppConstants.spacingMd),

      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,

        borderRadius: BorderRadius.circular(AppConstants.radiusMd),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),

          const SizedBox(width: AppConstants.spacingSm),

          Expanded(
            child: Text(
              _errorMessage!,

              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // LIFECYCLE MANAGEMENT
  // ========================================

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // ========================================
  // USER INTERFACE
  // ========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final authController = AuthScope.maybeOf(context);

    final isMockMode = authController == null;

    final isBusy = _isLoading || (authController?.isLoading ?? false);

    return Scaffold(
      appBar: AppBar(),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),

            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppConstants.screenPadding),

              child: Form(
                key: _formKey,

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    const SentryLogo(size: 64, showTitle: false),

                    const SizedBox(height: AppConstants.spacingLg),

                    Text(
                      'Create account',

                      style: theme.textTheme.headlineLarge,
                    ),

                    const SizedBox(height: AppConstants.spacingSm),

                    Text(
                      'Start your messaging journey.',

                      style: theme.textTheme.bodyMedium,
                    ),

                    const SizedBox(height: AppConstants.spacingLg),

                    // ==============================
                    // REGISTRATION ERROR
                    // ==============================
                    if (_errorMessage != null) ...[
                      _buildErrorMessage(context),

                      const SizedBox(height: AppConstants.spacingMd),
                    ],

                    // ==============================
                    // LEGACY PROFILE FIELD
                    // ==============================
                    if (isMockMode) ...[
                      CustomTextField(
                        controller: _nameController,

                        label: 'Full name',

                        hint: 'Enter your full name',

                        prefixIcon: Icons.person_outline,

                        textInputAction: TextInputAction.next,

                        validator: Validators.fullName,

                        enabled: !isBusy,
                      ),

                      const SizedBox(height: AppConstants.spacingMd),
                    ],

                    // ==============================
                    // EMAIL ADDRESS
                    // ==============================
                    CustomTextField(
                      controller: _emailController,

                      label: 'Email address',

                      hint: 'Enter your email address',

                      prefixIcon: Icons.email_outlined,

                      keyboardType: TextInputType.emailAddress,

                      textInputAction: TextInputAction.next,

                      validator: Validators.email,

                      enabled: !isBusy,
                    ),

                    const SizedBox(height: AppConstants.spacingMd),

                    // ==============================
                    // PASSWORD
                    // ==============================
                    CustomTextField(
                      controller: _passwordController,

                      label: 'Password',

                      hint: 'Create a password',

                      helperText: 'At least 8 characters',

                      prefixIcon: Icons.lock_outline,

                      isPassword: true,

                      textInputAction: TextInputAction.next,

                      validator: Validators.password,

                      enabled: !isBusy,
                    ),

                    const SizedBox(height: AppConstants.spacingMd),

                    // ==============================
                    // PASSWORD CONFIRMATION
                    // ==============================
                    CustomTextField(
                      controller: _confirmPasswordController,

                      label: 'Confirm password',

                      hint: 'Re-enter your password',

                      prefixIcon: Icons.lock_outline,

                      isPassword: true,

                      textInputAction: TextInputAction.done,

                      validator: (value) {
                        return Validators.confirmPassword(
                          value,
                          _passwordController.text,
                        );
                      },

                      enabled: !isBusy,

                      onSubmitted: (_) => _register(),
                    ),

                    const SizedBox(height: AppConstants.spacingLg),

                    // ==============================
                    // CREATE ACCOUNT BUTTON
                    // ==============================
                    CustomButton(
                      label: 'Create Account',

                      onPressed: isBusy ? null : _register,

                      isLoading: isBusy,

                      loadingLabel: 'Please wait...',
                    ),

                    const SizedBox(height: AppConstants.spacingMd),

                    // ==============================
                    // LOGIN NAVIGATION
                    // ==============================
                    Wrap(
                      alignment: WrapAlignment.center,

                      crossAxisAlignment: WrapCrossAlignment.center,

                      children: [
                        const Text('Already have an account?'),

                        TextButton(
                          onPressed: isBusy ? null : _openLogin,

                          child: const Text('Sign In'),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppConstants.spacingMd),

                    // ==============================
                    // ENVIRONMENT NOTICE
                    // ==============================
                    if (isMockMode)
                      Text(
                        'Prototype mode — use sample '
                        'information only.',

                        textAlign: TextAlign.center,

                        style: theme.textTheme.bodySmall,
                      )
                    else
                      Text(
                        'Create your PROJECT SENTRY '
                        'account using an email address '
                        'and password.',

                        textAlign: TextAlign.center,

                        style: theme.textTheme.bodySmall,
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
