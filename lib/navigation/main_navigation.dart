import 'package:material_ui/material_ui.dart';

import '../screens/chats/chats_screen.dart';
import '../screens/contacts/contacts_screen.dart';
import '../screens/settings/settings_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  late final List<Widget> _screens;

  static const List<String> _titles = ['Chats', 'Contacts', 'Settings'];

  @override
  void initState() {
    super.initState();

    _screens = [
      ChatsScreen(onNewChat: _openContacts),

      const ContactsScreen(),

      const SettingsScreen(),
    ];
  }

  void _selectTab(int index) {
    if (_selectedIndex == index) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    setState(() {
      _selectedIndex = index;
    });
  }

  void _openContacts() {
    _selectTab(1);
  }

  void _showSearchPreview() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Search functionality is planned for Phase 2.5.'),
        ),
      );
  }

  void _showAddContactPreview() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Contact management is planned for Phase 2.5.'),
        ),
      );
  }

  List<Widget> _buildAppBarActions() {
    switch (_selectedIndex) {
      case 0:
        return [
          IconButton(
            tooltip: 'Search conversations',
            icon: const Icon(Icons.search),
            onPressed: _showSearchPreview,
          ),
        ];

      case 1:
        return [
          IconButton(
            tooltip: 'Search contacts',
            icon: const Icon(Icons.search),
            onPressed: _showSearchPreview,
          ),
        ];

      default:
        return [];
    }
  }

  Widget? _buildFloatingActionButton() {
    switch (_selectedIndex) {
      case 0:
        return FloatingActionButton(
          heroTag: 'new_chat_fab',
          tooltip: 'New conversation',
          onPressed: _openContacts,
          child: const Icon(Icons.edit_outlined),
        );

      case 1:
        return FloatingActionButton(
          heroTag: 'add_contact_fab',
          tooltip: 'Add new contact',
          onPressed: _showAddContactPreview,
          child: const Icon(Icons.person_add_outlined),
        );

      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,

        title: Text(_titles[_selectedIndex]),

        actions: _buildAppBarActions(),
      ),

      body: SafeArea(
        top: false,

        bottom: false,

        child: IndexedStack(index: _selectedIndex, children: _screens),
      ),

      floatingActionButton: _buildFloatingActionButton(),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,

        onDestinationSelected: _selectTab,

        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),

            selectedIcon: Icon(Icons.chat_bubble),

            label: 'Chats',
          ),

          NavigationDestination(
            icon: Icon(Icons.people_outline),

            selectedIcon: Icon(Icons.people),

            label: 'Contacts',
          ),

          NavigationDestination(
            icon: Icon(Icons.settings_outlined),

            selectedIcon: Icon(Icons.settings),

            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
