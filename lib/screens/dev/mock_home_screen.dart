import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../widgets/common/sentry_logo.dart';
import '../../widgets/common/custom_button.dart';

class MockHomeScreen extends StatelessWidget {
  const MockHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppConstants.appName),
        automaticallyImplyLeading: false,
      ),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),

            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppConstants.screenPadding),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  const SentryLogo(size: 96, showTitle: false),

                  const SizedBox(height: AppConstants.spacingLg),

                  Text(
                    'Welcome!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineLarge,
                  ),

                  const SizedBox(height: AppConstants.spacingMd),

                  Text(
                    'Mock sign-in successful.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),

                  const SizedBox(height: AppConstants.spacingSm),

                  Text(
                    'The messaging interface will be '
                    'implemented in the next development phase.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),

                  const SizedBox(height: AppConstants.spacingXl),

                  CustomButton(
                    label: 'Log Out',
                    type: CustomButtonType.outlined,
                    icon: Icons.logout,
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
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
