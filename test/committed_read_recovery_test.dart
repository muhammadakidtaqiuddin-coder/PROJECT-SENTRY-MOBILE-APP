import 'package:flutter_test/flutter_test.dart';
import 'package:project_sentry_mobile_app/core/utils/committed_read_recovery.dart';

void main() {
  test('successful read is not repeated', () async {
    var calls = 0;
    expect(
      await recoverCommittedRead(
        read: () async => ++calls,
        isCurrent: () => true,
        isTransient: (_) => true,
      ),
      1,
    );
    expect(calls, 1);
  });
  test('transient read recovers', () async {
    var calls = 0;
    expect(
      await recoverCommittedRead(
        read: () async {
          if (++calls < 3) throw StateError('offline');
          return 42;
        },
        isCurrent: () => true,
        isTransient: (_) => true,
      ),
      42,
    );
    expect(calls, 3);
  });
  test('persistent transient failure is bounded', () async {
    var calls = 0;
    await expectLater(
      recoverCommittedRead<int>(
        read: () async {
          calls++;
          throw StateError('offline');
        },
        isCurrent: () => true,
        isTransient: (_) => true,
      ),
      throwsA(isA<CommittedReadUnavailable>()),
    );
    expect(calls, 3);
  });
  test('permanent failure is not retried', () async {
    var calls = 0;
    await expectLater(
      recoverCommittedRead<int>(
        read: () async {
          calls++;
          throw StateError('denied');
        },
        isCurrent: () => true,
        isTransient: (_) => false,
      ),
      throwsStateError,
    );
    expect(calls, 1);
  });
  test('session change discards read result', () async {
    var current = true;
    await expectLater(
      recoverCommittedRead(
        read: () async {
          current = false;
          return 42;
        },
        isCurrent: () => current,
        isTransient: (_) => true,
      ),
      throwsA(isA<CommittedReadSessionChanged>()),
    );
  });
  test('invalid session prevents read', () async {
    await expectLater(
      recoverCommittedRead(
        read: () async {
          fail('read must not execute');
        },
        isCurrent: () => false,
        isTransient: (_) => true,
      ),
      throwsA(isA<CommittedReadSessionChanged>()),
    );
  });
}
