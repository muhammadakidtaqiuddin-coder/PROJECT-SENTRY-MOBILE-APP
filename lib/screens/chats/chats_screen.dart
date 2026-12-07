import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

import '../../models/conversation_model.dart';

import '../../providers/messaging_controller.dart';
import '../../providers/security_controller.dart';

import '../../widgets/chats/conversation_tile.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({
    super.key,
    required this.controller,
    required this.securityController,
    required this.onOpenConversation,
    required this.onNewChat,
  });

  final MessagingController controller;
  final SecurityController securityController;

  final ValueChanged<ConversationModel> onOpenConversation;

  final VoidCallback onNewChat;

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final _searchController = TextEditingController();

  String _query = '';

  void _clearSearch() {
    _searchController.clear();

    setState(() {
      _query = '';
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildEmptyState({required bool isSearching}) {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.screenPadding),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSearching ? Icons.search_off : Icons.chat_bubble_outline,
              size: 72,
              color: theme.colorScheme.primary,
            ),

            const SizedBox(height: AppConstants.spacingLg),

            Text(
              isSearching
                  ? 'No matching conversations'
                  : 'No conversations yet',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(height: AppConstants.spacingSm),

            Text(
              isSearching
                  ? 'Try searching for another contact.'
                  : 'Start a conversation with a contact.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),

            const SizedBox(height: AppConstants.spacingLg),

            if (!isSearching)
              FilledButton.icon(
                onPressed: widget.onNewChat,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('New Chat'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingMd,
        AppConstants.spacingSm,
        AppConstants.spacingMd,
        AppConstants.spacingMd,
      ),
      child: TextField(
        key: const Key('chat_search_field'),

        controller: _searchController,

        textInputAction: TextInputAction.search,

        onChanged: (value) {
          setState(() {
            _query = value;
          });
        },

        decoration: InputDecoration(
          hintText: 'Search conversations',

          prefixIcon: const Icon(Icons.search),

          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear conversation search',
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close),
                )
              : null,

          filled: true,

          fillColor: theme.colorScheme.surfaceContainerHighest,

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildSimulationNotice() {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.spacingMd,
        0,
        AppConstants.spacingMd,
        AppConstants.spacingSm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),

          const SizedBox(width: AppConstants.spacingSm),

          Expanded(
            child: Text(
              'Prototype: account risk indicators '
              'are simulated.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationList() {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.controller,
        widget.securityController,
      ]),
      builder: (context, child) {
        final conversations = widget.controller.searchConversations(_query);

        if (conversations.isEmpty) {
          return _buildEmptyState(isSearching: _query.trim().isNotEmpty);
        }

        return ListView.separated(
          key: const PageStorageKey('conversation_list'),

          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,

          padding: const EdgeInsets.only(bottom: 88),

          itemCount: conversations.length,

          separatorBuilder: (context, index) {
            return const Divider(height: 1, indent: 80);
          },

          itemBuilder: (context, index) {
            final conversation = conversations[index];

            final contact = widget.controller.getConversationContact(
              conversation,
            );

            if (contact == null) {
              return const SizedBox.shrink();
            }

            final riskLevel = widget.securityController.getRiskLevel(
              contact.id,
            );

            return ConversationTile(
              key: ValueKey(conversation.id),

              conversation: conversation,

              contact: contact,

              currentUserId: widget.controller.currentUser.id,

              riskLevel: riskLevel,

              onTap: () {
                FocusScope.of(context).unfocus();

                widget.onOpenConversation(conversation);
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildSearchField(),

        _buildSimulationNotice(),

        Expanded(child: _buildConversationList()),
      ],
    );
  }
}
