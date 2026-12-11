import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/validators.dart';

import '../../navigation/app_routes.dart';
import '../../providers/auth_scope.dart';

import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();

  bool _isLoading = false;

  bool _isShowingConfirmation = false;

  String? _errorMessage;

  // ========================================
  // PASSWORD RESET REQUEST
  // ========================================

  Future<void> _sendResetLink() async {
    final authController = AuthScope.maybeOf(context);

    if (_isLoading ||
        _isShowingConfirmation ||
        (authController?.isLoading ?? false)) {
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

    // Legacy mock mode.
    if (authController == null) {
      await Future<void>.delayed(const Duration(milliseconds: 800));

      if (!mounted) return;

      await _confirmAndReturnToLogin(
        title: 'Reset request preview',
        message:
            'Your email passed validation. '
            'No reset email has been sent because '
            'Firebase Authentication is not connected yet.',
      );

      return;
    }

    // Real Firebase password reset.
    final result = await authController.sendPasswordReset(
      email: _emailController.text.trim(),
    );

    if (!mounted) return;

    if (result.isFailure) {
      setState(() {
        _isLoading = false;

        _errorMessage =
            result.message ??
            'Unable to process your request. '
                'Please try again.';
      });

      return;
    }

    await _confirmAndReturnToLogin(
      title: 'Password reset requested',
      message:
          'If an account exists for this email, '
          'password reset instructions will be sent.\n\n'
          'Please check your inbox and spam folder.',
    );
  }

  // ========================================
  // CONFIRMATION AND NAVIGATION
  // ========================================

  Future<void> _confirmAndReturnToLogin({
    required String title,
    required String message,
  }) async {
    if (!mounted || _isShowingConfirmation) {
      return;
    }

    // Stop the progress indicator BEFORE
    // displaying the confirmation dialog.
    setState(() {
      _isLoading = false;
      _isShowingConfirmation = true;
    });

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,

        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(Icons.mark_email_read_outlined, size: 48),

            title: Text(title),

            content: Text(message),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },

                child: const Text('OK'),
              ),
            ],
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _isShowingConfirmation = false;
        });
      }
    }

    if (!mounted) return;

    _returnToLogin();
  }

  // ========================================
  // LOGIN NAVIGATION
  // ========================================

  void _returnToLogin() {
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
      key: const Key('password_reset_error_message'),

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
    _emailController.dispose();

    super.dispose();
  }

  // ========================================
  // USER INTERFACE
  // ========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final colorScheme = theme.colorScheme;

    final authController = AuthScope.maybeOf(context);

    final isBusy =
        !_isShowingConfirmation &&
        (_isLoading || (authController?.isLoading ?? false));

    final isInteractionBlocked = isBusy || _isShowingConfirmation;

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
                    Center(
                      child: Container(
                        width: 96,
                        height: 96,

                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          shape: BoxShape.circle,
                        ),

                        child: Icon(
                          Icons.lock_reset_outlined,
                          size: 48,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),

                    const SizedBox(height: AppConstants.spacingXl),

                    Text(
                      'Forgot password?',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineLarge,
                    ),

                    const SizedBox(height: AppConstants.spacingMd),

                    Text(
                      'Enter the email address associated '
                      'with your account to request '
                      'a password reset link.',

                      textAlign: TextAlign.center,

                      style: theme.textTheme.bodyMedium,
                    ),

                    const SizedBox(height: AppConstants.spacingXl),

                    if (_errorMessage != null) ...[
                      _buildErrorMessage(context),

                      const SizedBox(height: AppConstants.spacingMd),
                    ],

                    CustomTextField(
                      controller: _emailController,

                      label: 'Email address',

                      hint: 'Enter your email address',

                      prefixIcon: Icons.email_outlined,

                      keyboardType: TextInputType.emailAddress,

                      textInputAction: TextInputAction.done,

                      validator: Validators.email,

                      enabled: !isInteractionBlocked,

                      onSubmitted: (_) => _sendResetLink(),
                    ),

                    const SizedBox(height: AppConstants.spacingLg),

                    CustomButton(
                      label: 'Send Reset Link',

                      onPressed: isInteractionBlocked ? null : _sendResetLink,

                      isLoading: isBusy,

                      loadingLabel: 'Please wait...',
                    ),

                    const SizedBox(height: AppConstants.spacingMd),

                    CustomButton(
                      label: 'Back to Sign In',

                      type: CustomButtonType.text,

                      onPressed: isInteractionBlocked ? null : _returnToLogin,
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
