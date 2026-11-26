import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../widgets/common/sentry_logo.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';
import '../../widgets/common/profile_avatar.dart';

/// Temporary development screen for UI component testing.
class ComponentShowcaseScreen extends StatefulWidget {
  const ComponentShowcaseScreen({super.key});

  @override
  State<ComponentShowcaseScreen> createState() =>
      _ComponentShowcaseScreenState();
}

class _ComponentShowcaseScreenState extends State<ComponentShowcaseScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;

  Future<void> _testLoading() async {
    setState(() {
      _isLoading = true;
    });

    await Future<void>.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('UI Components')),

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
                    const SentryLogo(
                      size: 100,
                      showTitle: true,
                      showTagline: true,
                    ),

                    const SizedBox(height: AppConstants.spacingXl),

                    const Text('Input Fields'),

                    const SizedBox(height: AppConstants.spacingMd),

                    CustomTextField(
                      controller: _emailController,
                      label: 'Email address',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Email is required.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: AppConstants.spacingMd),

                    CustomTextField(
                      controller: _passwordController,
                      label: 'Password',
                      prefixIcon: Icons.lock_outline,
                      isPassword: true,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Password is required.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: AppConstants.spacingXl),

                    const Text('Buttons'),

                    const SizedBox(height: AppConstants.spacingMd),

                    CustomButton(
                      label: 'Primary Button',
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          _showMessage('Validation passed.');
                        }
                      },
                    ),

                    const SizedBox(height: AppConstants.spacingSm),

                    CustomButton(
                      label: 'Outlined Button',
                      type: CustomButtonType.outlined,
                      onPressed: () {
                        _showMessage('Outlined button pressed.');
                      },
                    ),

                    CustomButton(
                      label: 'Text Button',
                      type: CustomButtonType.text,
                      onPressed: () {
                        _showMessage('Text button pressed.');
                      },
                    ),

                    CustomButton(
                      label: 'Destructive Button',
                      type: CustomButtonType.destructive,
                      icon: Icons.logout,
                      onPressed: () {
                        _showMessage('Destructive button preview.');
                      },
                    ),

                    const SizedBox(height: AppConstants.spacingSm),

                    CustomButton(
                      label: 'Test Loading State',
                      isLoading: _isLoading,
                      onPressed: _testLoading,
                    ),

                    const SizedBox(height: AppConstants.spacingSm),

                    const CustomButton(
                      label: 'Disabled Button',
                      onPressed: null,
                    ),

                    const SizedBox(height: AppConstants.spacingXl),

                    const Text('Profile Avatars'),

                    const SizedBox(height: AppConstants.spacingMd),

                    const Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppConstants.spacingLg,
                      runSpacing: AppConstants.spacingMd,
                      children: [
                        ProfileAvatar(
                          name: 'Aisyah Rahman',
                          status: AvatarStatus.online,
                        ),

                        ProfileAvatar(
                          name: 'Daniel Lee',
                          status: AvatarStatus.offline,
                        ),

                        ProfileAvatar(
                          name: 'Farah Mahmood',
                          status: AvatarStatus.suspicious,
                        ),

                        ProfileAvatar(
                          name: 'Project Sentry',
                          size: AppConstants.avatarLg,
                          status: AvatarStatus.highRisk,
                        ),
                      ],
                    ),

                    const SizedBox(height: AppConstants.spacingXxl),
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
