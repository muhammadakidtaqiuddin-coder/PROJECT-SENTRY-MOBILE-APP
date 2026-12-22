import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/contact.dart';
import '../models/contact_result.dart';
import '../models/directory_user.dart';
import '../services/contact_service.dart';

class ContactController extends ChangeNotifier {
  ContactController(this.service);
  final ContactService service;
  String? uid;
  int _generation = 0;
  bool _disposed = false;
  StreamSubscription<ContactResult<List<Contact>>>? _subscription;
  List<Contact> contacts = const [];
  Map<String, String> names = const {};
  bool loading = false;
  String? error;
  int _revision = 0;
  Object? _mutation;
  bool get mutationInProgress => _mutation != null;
  bool current(int generation) => !_disposed && generation == _generation;
  int get generation => _generation;
  void activate(String? next, {bool force = false}) {
    if (_disposed || (!force && uid == next)) return;
    final g = ++_generation;
    unawaited(_subscription?.cancel());
    _subscription = null;
    if (uid != next) _mutation = null;
    uid = next;
    contacts = const [];
    names = const {};
    error = null;
    loading = next != null;
    notifyListeners();
    if (next == null || !current(g)) return;
    _subscription = service.watchContacts().listen(
      (result) {
        if (!current(g)) return;
        loading = false;
        error = result.isFailure ? result.message : null;
        contacts = List.unmodifiable(result.data ?? const <Contact>[]);
        names = const {};
        final revision = ++_revision;
        notifyListeners();
        unawaited(_resolve(g, revision, contacts));
      },
      onError: (Object e) {
        if (!current(g)) return;
        loading = false;
        ++_revision;
        contacts = const [];
        names = const {};
        error = 'Unable to load contacts. Please retry.';
        notifyListeners();
      },
    );
  }

  Future<void> _resolve(int g, int revision, List<Contact> entries) async {
    final resolved = <String, String>{};
    for (final contact in entries) {
      if (!current(g) || revision != _revision) return;
      try {
        final result = await service.discoverUser(sentryId: contact.sentryId);
        if (!current(g) || revision != _revision) return;
        final user = result.data;
        if (user != null && contact.matchesDirectoryUser(user)) {
          resolved[contact.contactUid] = user.displayName;
        }
      } catch (_) {
        /* Keep identifier fallback. */
      }
    }
    if (!current(g) || revision != _revision) return;
    names = Map.unmodifiable(resolved);
    notifyListeners();
  }

  Future<ContactResult<T>> _operation<T>(
    Future<ContactResult<T>> Function() action,
  ) async {
    final g = generation;
    if (uid == null || _disposed) {
      return ContactResult<T>.failure(
        code: 'unauthenticated',
        description: 'Please sign in.',
      );
    }
    try {
      final result = await action();
      if (current(g)) {
        if (result.errorCode == 'committed-refresh-required') {
          refresh();
        }
        return result;
      }
    } catch (_) {
      if (current(g)) {
        return ContactResult<T>.failure(
          code: 'unknown',
          description: 'Contact operation failed.',
        );
      }
    }
    return ContactResult<T>.failure(
      code: 'session-changed',
      description: 'Your session changed.',
    );
  }

  Future<ContactResult<DirectoryUser>> discover(String id) =>
      _operation(() => service.discoverUser(sentryId: id));
  Future<ContactResult<T>> _mutate<T>(
    Future<ContactResult<T>> Function() action,
  ) async {
    if (_disposed || uid == null) return _operation(action);
    if (_mutation != null) {
      return ContactResult<T>.failure(
        code: 'operation-in-progress',
        description: 'Another contact operation is in progress.',
      );
    }
    final token = Object();
    final g = generation;
    _mutation = token;
    notifyListeners();
    try {
      if (!current(g)) {
        return ContactResult<T>.failure(
          code: 'session-changed',
          description: 'Your session changed.',
        );
      }
      return await _operation(action);
    } finally {
      if (identical(_mutation, token)) {
        _mutation = null;
        if (!_disposed) notifyListeners();
      }
    }
  }

  Future<ContactResult<Contact>> add(String id) =>
      _mutate(() => service.addContact(sentryId: id));
  Future<ContactResult<void>> remove(String id) =>
      _mutate(() => service.removeContact(contactUid: id));
  void refresh() => activate(uid, force: true);
  @override
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
