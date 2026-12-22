import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/utils/auth_session_guard.dart';

void main() {
  test('same UID after sign-out cannot revive an old operation', () async {
    final changes = StreamController<String?>.broadcast(sync: true);
    String? uid = 'a';
    final guard = AuthSessionGuard(
      uid: 'a',
      currentUid: () => uid,
      changes: changes.stream,
    );
    expect(guard.isCurrent, isTrue);
    uid = null;
    changes.add(null);
    uid = 'a';
    changes.add(uid);
    expect(guard.isCurrent, isFalse);
    await guard.close();
    expect(changes.hasListener, isFalse);
    await changes.close();
  });
  test('account switch and stream error invalidate operation', () async {
    final changes = StreamController<String?>.broadcast(sync: true);
    String? uid = 'a';
    final first = AuthSessionGuard(
      uid: 'a',
      currentUid: () => uid,
      changes: changes.stream,
    );
    uid = 'b';
    expect(first.isCurrent, isFalse);
    changes.add(uid);
    final second = AuthSessionGuard(
      uid: 'b',
      currentUid: () => uid,
      changes: changes.stream,
    );
    expect(second.isCurrent, isTrue);
    changes.addError(StateError('auth unavailable'));
    expect(second.isCurrent, isFalse);
    await first.close();
    await second.close();
    await changes.close();
  });
}
