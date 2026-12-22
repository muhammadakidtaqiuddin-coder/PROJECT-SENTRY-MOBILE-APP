import 'package:material_ui/material_ui.dart';

import '../../models/contact.dart';
import '../../providers/contact_controller.dart';
import '../../providers/contact_scope.dart';
import 'add_contact_screen.dart';

class ContactListScreen extends StatefulWidget {
  const ContactListScreen({super.key, required this.uid});
  final String uid;
  @override
  State<ContactListScreen> createState() => _ContactListScreenState();
}

class _ContactListScreenState extends State<ContactListScreen> {
  Object? _removalToken;
  ContactController? _sessionController;
  String? _sessionOwner;
  int? _sessionGeneration;
  bool _confirming = false;
  bool get _removing => _removalToken != null;

  void _syncSession(ContactController? controller) {
    final changed =
        !identical(controller, _sessionController) ||
        widget.uid != _sessionOwner ||
        controller?.uid != widget.uid;
    final refreshed = controller?.generation != _sessionGeneration;
    if (changed || (refreshed && _confirming)) {
      _removalToken = null;
      _confirming = false;
    }
    _sessionController = controller;
    _sessionOwner = widget.uid;
    _sessionGeneration = controller?.generation;
  }

  bool _live(ContactController c, String owner) =>
      mounted &&
      widget.uid == owner &&
      c.uid == owner &&
      identical(
        context.getInheritedWidgetOfExactType<ContactScope>()?.notifier,
        c,
      );

  Future<void> _remove(ContactController c, Contact contact) async {
    final owner = widget.uid;
    if (_removing || c.loading || c.mutationInProgress || !_live(c, owner)) {
      return;
    }
    final generation = c.generation;
    final token = Object();
    setState(() {
      _removalToken = token;
      _confirming = true;
    });
    try {
      final name = c.names[contact.contactUid];
      final label = name == null
          ? contact.sentryId
          : '$name (${contact.sentryId})';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Remove contact?'),
          content: Text(
            '$label\n\nThis removes the contact from your list only.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (!mounted ||
          !identical(_removalToken, token) ||
          confirmed != true ||
          !_live(c, owner) ||
          !c.current(generation) ||
          c.loading ||
          c.mutationInProgress ||
          !c.contacts.contains(contact)) {
        return;
      }
      if (ModalRoute.of(context)?.isCurrent != true) return;
      _confirming = false;
      final result = await c.remove(contact.contactUid);
      if (!mounted) return;
      if (!_live(c, owner) || !identical(_removalToken, token)) return;
      final committed = result.errorCode == 'committed-refresh-required';
      if (!c.current(generation) && !(committed && c.current(generation + 1))) {
        return;
      }
      if (ModalRoute.of(context)?.isCurrent != true) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            committed
                ? 'Contact removed. Refresh the list to confirm.'
                : result.message ??
                      (result.isSuccess
                          ? 'Contact removed.'
                          : 'Unable to remove contact.'),
          ),
        ),
      );
    } finally {
      if (mounted && identical(_removalToken, token)) {
        setState(() {
          _removalToken = null;
          _confirming = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ContactScope.maybeOf(context);
    _syncSession(c);
    if (c == null || c.uid != widget.uid) {
      return const Scaffold(body: Center(child: Text('Session unavailable')));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
        actions: [
          IconButton(
            onPressed: c.loading || c.mutationInProgress || _removing
                ? null
                : c.refresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh contacts',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: _removing || c.mutationInProgress
                    ? null
                    : () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => AddContactScreen(uid: widget.uid),
                        ),
                      ),
                child: const Text('Add Contact'),
              ),
            ),
            if (c.loading) const LinearProgressIndicator(),
            if (c.error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(c.error!),
                    TextButton(
                      onPressed: c.loading || c.mutationInProgress || _removing
                          ? null
                          : c.refresh,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            if (!c.loading && c.error == null && c.contacts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('No contacts yet.'),
                    Text('Add a contact using their SENTRY ID.'),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: c.contacts.length,
                itemBuilder: (context, i) {
                  final contact = c.contacts[i];
                  final name = c.names[contact.contactUid];

                  return ListTile(
                    key: ValueKey(contact.contactUid),
                    title: Text(name ?? contact.sentryId),
                    subtitle: name == null ? null : Text(contact.sentryId),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Remove contact',
                      onPressed: _removing || c.loading || c.mutationInProgress
                          ? null
                          : () => _remove(c, contact),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
