import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.screenPadding),

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Container(
              width: 112,
              height: 112,

              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),

              child: Icon(
                Icons.people_outline,
                size: 52,
                color: colorScheme.onPrimaryContainer,
              ),
            ),

            const SizedBox(height: AppConstants.spacingLg),

            Text(
              'No contacts yet',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(height: AppConstants.spacingSm),

            Text(
              'Your messaging contacts will appear here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),

            const SizedBox(height: AppConstants.spacingLg),

            OutlinedButton.icon(
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Add Contact'),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Contact management is planned for Phase 2.5.',
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
