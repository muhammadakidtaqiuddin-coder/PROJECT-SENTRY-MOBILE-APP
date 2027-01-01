import 'dart:math';

/// Generates identifiers for logical message sends.
///
/// A new identifier must be allocated only when creating
/// a new logical message, never when retrying it.
final class MessageIdGenerator {
  const MessageIdGenerator._();

  static const int byteCount = 16;

  static const int identifierLength = 32;

  static final Random _random = Random.secure();

  static String generate() {
    final buffer = StringBuffer();

    for (var index = 0; index < byteCount; index++) {
      final value = _random.nextInt(256);

      buffer.write(value.toRadixString(16).padLeft(2, '0'));
    }

    return buffer.toString();
  }
}
