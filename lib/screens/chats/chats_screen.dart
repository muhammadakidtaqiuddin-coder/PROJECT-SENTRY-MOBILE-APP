
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({
    super.key,
    required this.onNewChat,
  });

  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(
          AppConstants.screenPadding,
        ),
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
                Icons.chat_bubble_outline,
                size: 52,
                color: colorScheme.onPrimaryContainer,
              ),
            ),

            const SizedBox(
              height: AppConstants.spacingLg,
            ),

            Text(
              'No conversations yet',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(
              height: AppConstants.spacingSm,
            ),

            Text(
              'Start a conversation with one of your contacts.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),

            const SizedBox(
              height: AppConstants.spacingLg,
            ),

            FilledButton.icon(
              onPressed: onNewChat,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('New Chat'),
            ),
          ],
        ),
      ),
    );
  }
}
