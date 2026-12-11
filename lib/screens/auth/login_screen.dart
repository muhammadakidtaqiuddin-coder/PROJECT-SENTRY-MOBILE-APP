import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/validators.dart';

import '../../navigation/app_routes.dart';

import '../../providers/auth_scope.dart';

import '../../widgets/common/sentry_logo.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();

  final _passwordController = TextEditingController();

  bool _isLoading = false;

  String? _errorMessage;

  // ========================================
  // AUTHENTICATION
  // ========================================

  Future<void> _signIn() async {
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
    // LEGACY UI TEST MODE
    // ======================================

    if (authController == null) {
      await _performMockSignIn();
      return;
    }

    // ======================================
    // FIREBASE AUTHENTICATION
    // ======================================

    final result = await authController.signIn(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) {
      return;
    }

    _passwordController.clear();

    setState(() {
      _isLoading = false;

      if (result.isFailure) {
        _errorMessage =
            result.message ?? 'Unable to sign in. Please try again.';
      }
    });

    // AuthGate automatically displays the
    // authenticated interface when Firebase
    // emits the authenticated session.
  }

  // ========================================
  // LEGACY MOCK AUTHENTICATION
  // ========================================

  Future<void> _performMockSignIn() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));

    if (!mounted) {
      return;
    }

    _passwordController.clear();

    setState(() {
      _isLoading = false;
    });

    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
  }

  // ========================================
  // NAVIGATION
  // ========================================

  void _openRegistration() {
    Navigator.of(context).pushNamed(AppRoutes.register);
  }

  void _openForgotPassword() {
    Navigator.of(context).pushNamed(AppRoutes.forgotPassword);
  }

  // ========================================
  // LIFECYCLE
  // ========================================

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  // ========================================
  // ERROR MESSAGE
  // ========================================

  Widget _buildErrorMessage(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      key: const Key('login_error_message'),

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
  // USER INTERFACE
  // ========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final authController = AuthScope.maybeOf(context);

    final isMockMode = authController == null;

    final isBusy = _isLoading || (authController?.isLoading ?? false);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),

            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.screenPadding,
                vertical: AppConstants.spacingLg,
              ),

              child: Form(
                key: _formKey,

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    const SentryLogo(size: 88, showTitle: true),

                    const SizedBox(height: AppConstants.spacingXl),

                    Text('Welcome back', style: theme.textTheme.headlineLarge),

                    const SizedBox(height: AppConstants.spacingSm),

                    Text(
                      'Sign in to continue messaging.',
                      style: theme.textTheme.bodyMedium,
                    ),

                    const SizedBox(height: AppConstants.spacingLg),

                    // ==============================
                    // ERROR MESSAGE
                    // ==============================
                    if (_errorMessage != null) ...[
                      _buildErrorMessage(context),

                      const SizedBox(height: AppConstants.spacingMd),
                    ],

                    // ==============================
                    // EMAIL INPUT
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
                    // PASSWORD INPUT
                    // ==============================
                    CustomTextField(
                      controller: _passwordController,

                      label: 'Password',

                      hint: 'Enter your password',

                      prefixIcon: Icons.lock_outline,

                      isPassword: true,

                      textInputAction: TextInputAction.done,

                      validator: Validators.loginPassword,

                      enabled: !isBusy,

                      onSubmitted: (_) => _signIn(),
                    ),

                    // ==============================
                    // FORGOT PASSWORD
                    // ==============================
                    Align(
                      alignment: Alignment.centerRight,

                      child: TextButton(
                        onPressed: isBusy ? null : _openForgotPassword,

                        child: const Text('Forgot password?'),
                      ),
                    ),

                    const SizedBox(height: AppConstants.spacingSm),

                    // ==============================
                    // SIGN IN BUTTON
                    // ==============================
                    CustomButton(
                      label: 'Sign In',

                      isLoading: isBusy,

                      loadingLabel: 'Signing in...',

                      onPressed: isBusy ? null : _signIn,
                    ),

                    const SizedBox(height: AppConstants.spacingLg),

                    const Row(
                      children: [
                        Expanded(child: Divider()),

                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppConstants.spacingMd,
                          ),

                          child: Text('or'),
                        ),

                        Expanded(child: Divider()),
                      ],
                    ),

                    const SizedBox(height: AppConstants.spacingLg),

                    // ==============================
                    // REGISTRATION BUTTON
                    // ==============================
                    CustomButton(
                      label: 'Create an Account',

                      type: CustomButtonType.outlined,

                      onPressed: isBusy ? null : _openRegistration,
                    ),

                    const SizedBox(height: AppConstants.spacingXl),

                    // ==============================
                    // ENVIRONMENT NOTICE
                    // ==============================
                    if (isMockMode)
                      Text(
                        'Prototype mode — use sample '
                        'credentials only. Real authentication '
                        'is not connected yet.',

                        textAlign: TextAlign.center,

                        style: theme.textTheme.bodySmall,
                      )
                    else
                      Text(
                        'Sign in using your registered '
                        'PROJECT SENTRY account.',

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
