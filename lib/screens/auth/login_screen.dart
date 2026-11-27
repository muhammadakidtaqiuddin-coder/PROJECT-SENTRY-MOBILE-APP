import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/validators.dart';

import '../../widgets/common/sentry_logo.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

import '../../navigation/app_routes.dart';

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

  Future<void> _signIn() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    // Simulated authentication.
    // Replace with Firebase Authentication in Phase 3.
    await Future<void>.delayed(const Duration(milliseconds: 800));

    if (!mounted) return;

    _passwordController.clear();

    setState(() {
      _isLoading = false;
    });

    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
  }

  void _openRegistration() {
    Navigator.of(context).pushNamed(AppRoutes.register);
  }

  void _openForgotPassword() {
    Navigator.of(context).pushNamed(AppRoutes.forgotPassword);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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

                    CustomTextField(
                      controller: _emailController,
                      label: 'Email address',
                      hint: 'Enter your email address',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: Validators.email,
                      enabled: !_isLoading,
                    ),

                    const SizedBox(height: AppConstants.spacingMd),

                    CustomTextField(
                      controller: _passwordController,
                      label: 'Password',
                      hint: 'Enter your password',
                      prefixIcon: Icons.lock_outline,
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      validator: Validators.loginPassword,
                      enabled: !_isLoading,
                      onSubmitted: (_) => _signIn(),
                    ),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _isLoading ? null : _openForgotPassword,
                        child: const Text('Forgot password?'),
                      ),
                    ),

                    const SizedBox(height: AppConstants.spacingSm),

                    CustomButton(
                      label: 'Sign In',
                      isLoading: _isLoading,
                      loadingLabel: 'Signing in...',
                      onPressed: _signIn,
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

                    CustomButton(
                      label: 'Create an Account',
                      type: CustomButtonType.outlined,
                      onPressed: _isLoading ? null : _openRegistration,
                    ),

                    const SizedBox(height: AppConstants.spacingXl),

                    Text(
                      'Prototype mode — use sample '
                      'credentials only. Real authentication '
                      'is not connected yet.',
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
