import 'package:material_ui/material_ui.dart';

import '../models/conversation_model.dart';
import '../models/user_model.dart';

import '../providers/messaging_controller.dart';
import '../providers/security_controller.dart';

import '../screens/chats/chats_screen.dart';
import '../screens/chats/chat_screen.dart';
import '../screens/contacts/contacts_screen.dart';
import '../screens/settings/settings_screen.dart';

import '../widgets/chats/unread_badge.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  late final MessagingController _messagingController;

  late final SecurityController _securityController;

  late final List<Widget> _screens;

  static const List<String> _titles = ['Chats', 'Contacts', 'Settings'];

  // ==========================================
  // INITIALIZATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    _messagingController = MessagingController();

    _securityController = SecurityController();

    _screens = [
      ChatsScreen(
        controller: _messagingController,

        securityController: _securityController,

        onOpenConversation: _openConversation,

        onNewChat: _openContacts,
      ),

      ContactsScreen(
        controller: _messagingController,

        onContactSelected: _openContact,
      ),

      const SettingsScreen(),
    ];
  }

  // ==========================================
  // TAB NAVIGATION
  // ==========================================

  void _selectTab(int index) {
    if (_selectedIndex == index) {
      return;
    }

    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    setState(() {
      _selectedIndex = index;
    });
  }

  void _openContacts() {
    _selectTab(1);
  }

  // ==========================================
  // CONTACT SELECTION
  // ==========================================

  void _openContact(UserModel contact) {
    final conversation = _messagingController.startConversation(contact.id);

    // Return to Chats when the conversation
    // screen is closed.
    _selectTab(0);

    _openConversation(conversation);
  }

  // ==========================================
  // OPEN INDIVIDUAL CONVERSATION
  // ==========================================

  void _openConversation(ConversationModel conversation) {
    FocusScope.of(context).unfocus();

    _messagingController.markConversationAsRead(conversation.id);

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          controller: _messagingController,

          securityController: _securityController,

          conversationId: conversation.id,
        ),
      ),
    );
  }

  // ==========================================
  // CHAT NAVIGATION ICON
  // ==========================================

  Widget _buildChatsIcon(bool selected) {
    final unreadCount = _messagingController.totalUnreadCount;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(selected ? Icons.chat_bubble : Icons.chat_bubble_outline),

        if (unreadCount > 0)
          Positioned(
            top: -10,
            right: -16,
            child: UnreadBadge(count: unreadCount),
          ),
      ],
    );
  }

  // ==========================================
  // FLOATING ACTION BUTTON
  // ==========================================

  Widget? _buildFloatingActionButton() {
    if (_selectedIndex != 0) {
      return null;
    }

    return FloatingActionButton(
      key: const Key('new_conversation_fab'),

      heroTag: 'new_chat_fab',

      tooltip: 'New conversation',

      onPressed: _openContacts,

      child: const Icon(Icons.edit_outlined),
    );
  }

  // ==========================================
  // CONTROLLER LIFECYCLE
  // ==========================================

  @override
  void dispose() {
    _messagingController.dispose();

    _securityController.dispose();

    super.dispose();
  }

  // ==========================================
  // MAIN NAVIGATION SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,

        title: Text(_titles[_selectedIndex]),
      ),

      body: SafeArea(
        top: false,
        bottom: false,

        child: IndexedStack(index: _selectedIndex, children: _screens),
      ),

      floatingActionButton: _buildFloatingActionButton(),

      bottomNavigationBar: ListenableBuilder(
        listenable: _messagingController,

        builder: (context, child) {
          return NavigationBar(
            selectedIndex: _selectedIndex,

            onDestinationSelected: _selectTab,

            destinations: [
              NavigationDestination(
                icon: _buildChatsIcon(false),

                selectedIcon: _buildChatsIcon(true),

                label: 'Chats',
              ),

              const NavigationDestination(
                icon: Icon(Icons.people_outline),

                selectedIcon: Icon(Icons.people),

                label: 'Contacts',
              ),

              const NavigationDestination(
                icon: Icon(Icons.settings_outlined),

                selectedIcon: Icon(Icons.settings),

                label: 'Settings',
              ),
            ],
          );
        },
      ),
    );
  }
}
