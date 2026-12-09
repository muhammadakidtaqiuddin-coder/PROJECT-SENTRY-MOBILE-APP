import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/utils/auth_error_mapper.dart';

void main() {
  group('Authentication error mapper', () {
    // TEST 01
    test('Maps invalid email', () {
      expect(
        AuthErrorMapper.messageForCode('invalid-email'),
        'Please enter a valid email address.',
      );
    });

    // TEST 02
    test('Maps incorrect credentials consistently', () {
      final wrongPassword = AuthErrorMapper.messageForCode('wrong-password');

      final missingUser = AuthErrorMapper.messageForCode('user-not-found');

      final invalidCredential = AuthErrorMapper.messageForCode(
        'invalid-credential',
      );

      expect(wrongPassword, 'Invalid email address or password.');

      expect(missingUser, wrongPassword);
      expect(invalidCredential, wrongPassword);
    });

    // TEST 03
    test('Maps duplicate registration email', () {
      expect(
        AuthErrorMapper.messageForCode('email-already-in-use'),
        contains('Unable to register'),
      );
    });

    // TEST 04
    test('Maps weak password', () {
      expect(
        AuthErrorMapper.messageForCode('weak-password'),
        'Please choose a stronger password.',
      );
    });

    // TEST 05
    test('Maps disabled account', () {
      expect(
        AuthErrorMapper.messageForCode('user-disabled'),
        contains('contact support'),
      );
    });

    // TEST 06
    test('Maps rate-limited requests', () {
      expect(
        AuthErrorMapper.messageForCode('too-many-requests'),
        contains('Too many attempts'),
      );
    });

    // TEST 07
    test('Maps network failures', () {
      expect(
        AuthErrorMapper.messageForCode('network-request-failed'),
        contains('internet connection'),
      );
    });

    // TEST 08
    test('Maps disabled authentication method', () {
      expect(
        AuthErrorMapper.messageForCode('operation-not-allowed'),
        contains('unavailable'),
      );
    });

    // TEST 09
    test('Maps missing credentials', () {
      expect(
        AuthErrorMapper.messageForCode('missing-email'),
        'Email address is required.',
      );

      expect(
        AuthErrorMapper.messageForCode('missing-password'),
        'Password is required.',
      );
    });

    // TEST 10
    test('Unknown errors use safe fallback', () {
      expect(
        AuthErrorMapper.messageForCode('unexpected-internal-error'),
        'Authentication could not be completed. '
        'Please try again.',
      );
    });
  });
}
