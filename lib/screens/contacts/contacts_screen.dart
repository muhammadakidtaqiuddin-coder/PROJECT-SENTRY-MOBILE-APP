import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

import '../../models/user_model.dart';

import '../../providers/messaging_controller.dart';

import '../../widgets/common/profile_avatar.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({
    super.key,
    required this.controller,
    required this.onContactSelected,
  });

  final MessagingController controller;

  final ValueChanged<UserModel> onContactSelected;

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppConstants.spacingMd,
            AppConstants.spacingSm,
            AppConstants.spacingMd,
            AppConstants.spacingMd,
          ),

          child: TextField(
            key: const Key('contact_search_field'),

            controller: _searchController,

            textInputAction: TextInputAction.search,

            onChanged: (value) {
              setState(() {
                _query = value;
              });
            },

            decoration: InputDecoration(
              hintText: 'Search contacts',

              prefixIcon: const Icon(Icons.search),

              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear contact search',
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
        ),

        Expanded(
          child: ListenableBuilder(
            listenable: widget.controller,

            builder: (context, child) {
              final contacts = widget.controller.searchContacts(_query);

              if (contacts.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppConstants.screenPadding),

                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        Icon(
                          Icons.person_search_outlined,
                          size: 64,
                          color: theme.colorScheme.primary,
                        ),

                        const SizedBox(height: AppConstants.spacingMd),

                        Text(
                          'No contacts found',

                          style: theme.textTheme.titleLarge,
                        ),

                        const SizedBox(height: AppConstants.spacingSm),

                        const Text(
                          'Try another name, email or phone number.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppConstants.spacingMd,
                      vertical: AppConstants.spacingSm,
                    ),

                    child: Text(
                      '${contacts.length} contacts',

                      style: theme.textTheme.bodySmall,
                    ),
                  ),

                  Expanded(
                    child: ListView.separated(
                      key: const PageStorageKey('contact_list'),

                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,

                      padding: const EdgeInsets.only(bottom: 16),

                      itemCount: contacts.length,

                      separatorBuilder: (context, index) {
                        return const Divider(height: 1, indent: 80);
                      },

                      itemBuilder: (context, index) {
                        final contact = contacts[index];

                        return ListTile(
                          key: ValueKey('contact_${contact.id}'),

                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppConstants.spacingMd,

                            vertical: AppConstants.spacingSm,
                          ),

                          leading: ProfileAvatar(
                            name: contact.displayName,

                            imageUrl: contact.avatarUrl,

                            size: AppConstants.avatarMd,

                            status: contact.isOnline
                                ? AvatarStatus.online
                                : AvatarStatus.offline,
                          ),

                          title: Text(
                            contact.displayName,

                            maxLines: 1,

                            overflow: TextOverflow.ellipsis,
                          ),

                          subtitle: Text(
                            contact.phoneNumber ?? contact.email,

                            maxLines: 1,

                            overflow: TextOverflow.ellipsis,
                          ),

                          trailing: Icon(
                            Icons.chat_bubble_outline,

                            color: theme.colorScheme.primary,
                          ),

                          onTap: () {
                            FocusScope.of(context).unfocus();

                            widget.onContactSelected(contact);
                          },
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
