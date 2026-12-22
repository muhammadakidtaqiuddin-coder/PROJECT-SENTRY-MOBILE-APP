import 'package:material_ui/material_ui.dart';

import '../../core/constants/sentry_id_constants.dart';
import '../../models/directory_user.dart';
import '../../providers/contact_controller.dart';
import '../../providers/contact_scope.dart';

class AddContactScreen extends StatefulWidget {
  const AddContactScreen({super.key, required this.uid});
  final String uid;
  @override
  State<AddContactScreen> createState() => _AddContactScreenState();
}

class _AddContactScreenState extends State<AddContactScreen> {
  final _input = TextEditingController();
  DirectoryUser? _found;
  String? _error;
  bool _busy = false;
  ContactController? _sessionController;
  int? _sessionGeneration;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = ContactScope.maybeOf(context);
    if (!identical(controller, _sessionController) ||
        controller?.generation != _sessionGeneration) {
      _sessionController = controller;
      _sessionGeneration = controller?.generation;
      _busy = false;
      _found = null;
      _error = null;
      _input.clear();
    }
  }

  bool _isLive(ContactController c) =>
      mounted &&
      identical(
        context.getInheritedWidgetOfExactType<ContactScope>()?.notifier,
        c,
      ) &&
      c.uid == widget.uid;

  @override
  void didUpdateWidget(covariant AddContactScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _busy = false;
      _found = null;
      _error = null;
      _input.clear();
    }
  }

  Future<void> _search(ContactController c) async {
    if (_busy || !_isLive(c)) return;
    final id = SentryIdConstants.normalize(_input.text);
    if (!SentryIdConstants.isValid(id)) {
      setState(() {
        _found = null;
        _error = 'Please enter a valid SENTRY ID.';
      });
      return;
    }
    final g = c.generation;
    setState(() {
      _input.text = id;
      _busy = true;
      _found = null;
      _error = null;
    });
    final result = await c.discover(id);
    if (!_isLive(c) || !c.current(g)) return;
    setState(() {
      _busy = false;
      final user = result.data;
      _found = result.isSuccess && user != null && user.sentryId == id
          ? user
          : null;
      _error = result.isSuccess && _found == null
          ? 'The contact identity could not be verified.'
          : result.message;
    });
  }

  bool _alreadyAdded(ContactController c, DirectoryUser user) => c.contacts.any(
    (contact) =>
        contact.contactUid == user.uid || contact.sentryId == user.sentryId,
  );

  Future<void> _add(ContactController c) async {
    final user = _found;
    if (_busy ||
        c.mutationInProgress ||
        !_isLive(c) ||
        user == null ||
        user.uid == widget.uid ||
        _alreadyAdded(c, user) ||
        user.sentryId != SentryIdConstants.normalize(_input.text)) {
      return;
    }
    final g = c.generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await c.add(user.sentryId);
    if (!mounted) return;
    if (!_isLive(c)) {
      return;
    }
    final committed = result.errorCode == 'committed-refresh-required';
    if (!c.current(g) && !(committed && c.current(g + 1))) return;
    setState(() {
      _busy = false;
      _error = result.message;
      if (committed || result.errorCode == 'already-exists') _found = null;
    });
    if ((result.isSuccess || committed) &&
        ModalRoute.of(context)?.isCurrent == true) {
      if (committed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contact saved. Refresh the list to confirm.'),
          ),
        );
      }
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ContactScope.maybeOf(context);
    if (c == null || c.uid != widget.uid) {
      return const Scaffold(body: Center(child: Text('Session unavailable')));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Add Contact')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Enter the SENTRY ID shared by your contact.'),
            TextField(
              controller: _input,
              enabled: !_busy,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              onSubmitted: (_) => _search(c),
              decoration: const InputDecoration(labelText: 'SENTRY ID'),
              onChanged: (_) => setState(() {
                _found = null;
                _error = null;
              }),
            ),
            FilledButton(
              onPressed: _busy ? null : () => _search(c),
              child: const Text('Search User'),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) Text(_error!),
            if (_found != null) ...[
              ListTile(
                title: Text(_found!.displayName),
                subtitle: Text(_found!.sentryId),
              ),
              FilledButton(
                onPressed:
                    _busy ||
                        c.mutationInProgress ||
                        _found!.uid == widget.uid ||
                        _alreadyAdded(c, _found!)
                    ? null
                    : () => _add(c),
                child: const Text('Add to Contacts'),
              ),
              if (_found!.uid == widget.uid)
                const Text('You cannot add yourself.'),
              if (_alreadyAdded(c, _found!))
                const Text('This user is already in your contacts.'),
            ],
          ],
        ),
      ),
    );
  }
}
