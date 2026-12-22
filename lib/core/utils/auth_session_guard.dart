import 'dart:async';

/// A single operation's authentication lifetime. Invalidation is irreversible.
class AuthSessionGuard {
  AuthSessionGuard({
    required this.uid,
    required this._currentUid,
    required Stream<String?> changes,
  }) {
    _subscription = changes.listen(
      (next) {
        if (next != uid) _invalid = true;
      },
      onError: (Object error, StackTrace stack) {
        _invalid = true;
      },
      onDone: () {
        _invalid = true;
      },
    );
  }

  final String uid;
  final String? Function() _currentUid;
  late final StreamSubscription<String?> _subscription;
  bool _invalid = false;

  bool get isCurrent => !_invalid && _currentUid() == uid;

  Future<void> close() async {
    _invalid = true;
    await _subscription.cancel();
  }
}
