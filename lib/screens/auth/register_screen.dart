
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/validators.dart';

import '../../widgets/common/sentry_logo.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() =>
      _RegisterScreenState();
}

class _RegisterScreenState
    extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController =
      TextEditingController();

  bool _isLoading = false;

  Future<void> _register() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    // Mock registration only.
    await Future<void>.delayed(
      const Duration(milliseconds: 800),
    );

    if (!mounted) return;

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
          icon: const Icon(
            Icons.check_circle_outline,
            size: 48,
          ),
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

    if (!mounted) return;

    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 480,
            ),

            child: SingleChildScrollView(
              padding: const EdgeInsets.all(
                AppConstants.screenPadding,
              ),

              child: Form(
                key: _formKey,

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,

                  children: [
                    const SentryLogo(
                      size: 64,
                      showTitle: false,
                    ),

                    const SizedBox(
                      height: AppConstants.spacingLg,
                    ),

                    Text(
                      'Create account',
                      style: theme.textTheme.headlineLarge,
                    ),

                    const SizedBox(
                      height: AppConstants.spacingSm,
                    ),

                    Text(
                      'Start your messaging journey.',
                      style: theme.textTheme.bodyMedium,
                    ),

                    const SizedBox(
                      height: AppConstants.spacingLg,
                    ),

                    CustomTextField(
                      controller: _nameController,
                      label: 'Full name',
                      hint: 'Enter your full name',
                      prefixIcon: Icons.person_outline,
                      textInputAction:
                          TextInputAction.next,
                      validator: Validators.fullName,
                      enabled: !_isLoading,
                    ),

                    const SizedBox(
                      height: AppConstants.spacingMd,
                    ),

                    CustomTextField(
                      controller: _emailController,
                      label: 'Email address',
                      hint: 'Enter your email address',
                      prefixIcon: Icons.email_outlined,
                      keyboardType:
                          TextInputType.emailAddress,
                      textInputAction:
                          TextInputAction.next,
                      validator: Validators.email,
                      enabled: !_isLoading,
                    ),

                    const SizedBox(
                      height: AppConstants.spacingMd,
                    ),

                    CustomTextField(
                      controller: _passwordController,
                      label: 'Password',
                      hint: 'Create a password',
                      helperText: 'At least 8 characters',
                      prefixIcon: Icons.lock_outline,
                      isPassword: true,
                      textInputAction:
                          TextInputAction.next,
                      validator: Validators.password,
                      enabled: !_isLoading,
                    ),

                    const SizedBox(
                      height: AppConstants.spacingMd,
                    ),

                    CustomTextField(
                      controller:
                          _confirmPasswordController,
                      label: 'Confirm password',
                      hint: 'Re-enter your password',
                      prefixIcon: Icons.lock_outline,
                      isPassword: true,
                      textInputAction:
                          TextInputAction.done,
                      validator: (value) {
                        return Validators.confirmPassword(
                          value,
                          _passwordController.text,
                        );
                      },
                      enabled: !_isLoading,
                      onSubmitted: (_) => _register(),
                    ),

                    const SizedBox(
                      height: AppConstants.spacingLg,
                    ),

                    CustomButton(
                      label: 'Create Account',
                      onPressed: _register,
                      isLoading: _isLoading,
                      loadingLabel: 'Please wait...',
                    ),

                    const SizedBox(
                      height: AppConstants.spacingMd,
                    ),

                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment:
                          WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Already have an account?',
                        ),
                        TextButton(
                          onPressed: _isLoading
                              ? null
                              : () {
                                  Navigator.of(context)
                                      .pop();
                                },
                          child: const Text('Sign In'),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: AppConstants.spacingMd,
                    ),

                    Text(
                      'Prototype mode — use sample '
                      'information only.',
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
