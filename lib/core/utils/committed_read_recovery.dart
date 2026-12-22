/// Retries only confirmed post-commit reads, never the mutation itself.
Future<T> recoverCommittedRead<T>({
  required Future<T> Function() read,
  required bool Function() isCurrent,
  required bool Function(Object) isTransient,
}) async {
  for (var attempt = 0; ; attempt++) {
    if (!isCurrent()) throw const CommittedReadSessionChanged();
    try {
      final result = await read();
      if (!isCurrent()) throw const CommittedReadSessionChanged();
      return result;
    } catch (error) {
      if (!isCurrent()) throw const CommittedReadSessionChanged();
      if (!isTransient(error)) rethrow;
      if (attempt == 2) throw const CommittedReadUnavailable();
      await Future<void>.delayed(Duration(milliseconds: 100 * (attempt + 1)));
    }
  }
}

class CommittedReadUnavailable implements Exception {
  const CommittedReadUnavailable();
}

class CommittedReadSessionChanged implements Exception {
  const CommittedReadSessionChanged();
}

bool isTransientReadCode(String code) => const {
  'unavailable',
  'deadline-exceeded',
  'aborted',
  'resource-exhausted',
  'network-request-failed',
}.contains(code);
