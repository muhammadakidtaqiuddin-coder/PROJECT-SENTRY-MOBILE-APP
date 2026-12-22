import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/utils/contact_error_mapper.dart';

void main() {
  group('ContactErrorMapper - Known errors', () {
    const expectedMessages = <String, String>{
      'unauthenticated': 'Please sign in to continue.',

      'permission-denied':
          'You do not have permission to perform '
          'this contact operation.',

      'invalid-sentry-id': 'Please enter a valid SENTRY ID.',

      'invalid-contact-uid': 'The selected contact is invalid.',

      'identity-not-registered':
          'Your SENTRY identity is not ready. '
          'Please try again.',

      'self-contact': 'You cannot add yourself as a contact.',

      'already-exists': 'This user is already in your contacts.',

      'user-not-found': 'No user was found with this SENTRY ID.',

      'not-found': 'The requested contact could not be found.',

      'invalid-directory-data':
          'The requested user information '
          'could not be loaded correctly.',

      'invalid-contact-data':
          'The contact information could not '
          'be loaded correctly.',

      'identity-mismatch': 'The contact identity could not be verified.',

      'session-changed':
          'Your account session has changed. '
          'Please try again.',

      'operation-in-progress':
          'Another contact operation is in progress. '
          'Please wait.',

      'unavailable':
          'Unable to connect. '
          'Please check your internet connection '
          'and try again.',

      'network-request-failed':
          'Unable to connect. '
          'Please check your internet connection '
          'and try again.',

      'deadline-exceeded':
          'The contact operation timed out. '
          'Please try again.',

      'resource-exhausted':
          'The service is temporarily busy. '
          'Please try again later.',

      'aborted':
          'The contact operation was interrupted. '
          'Please try again.',

      'cancelled': 'The contact operation was cancelled.',
    };

    var testNumber = 1;

    for (final entry in expectedMessages.entries) {
      final identifier = testNumber.toString().padLeft(2, '0');

      test('CEM-$identifier: Maps ${entry.key}', () {
        expect(ContactErrorMapper.getMessage(entry.key), entry.value);
      });

      testNumber++;
    }
  });

  group('ContactErrorMapper - Safe fallback', () {
    const fallback =
        'The contact operation could not be completed. '
        'Please try again.';

    test('CEM-21: Maps unknown error to safe fallback', () {
      expect(ContactErrorMapper.getMessage('unknown-error'), fallback);
    });

    test('CEM-22: Handles empty error code', () {
      expect(ContactErrorMapper.getMessage(''), fallback);
    });

    test('CEM-23: Handles whitespace error code', () {
      expect(ContactErrorMapper.getMessage('   '), fallback);
    });

    test('CEM-24: Does not expose raw exception details', () {
      const rawError = 'Internal exception: users/test_user_001/contacts';

      final result = ContactErrorMapper.getMessage(rawError);

      expect(result, fallback);
      expect(result, isNot(contains('test_user_001')));
      expect(result, isNot(contains('Internal exception')));
    });

    test('CEM-25: Network errors use consistent messages', () {
      expect(
        ContactErrorMapper.getMessage('unavailable'),
        ContactErrorMapper.getMessage('network-request-failed'),
      );
    });

    test('CEM-26: Distinguishes user and contact not found', () {
      expect(
        ContactErrorMapper.getMessage('user-not-found'),
        isNot(ContactErrorMapper.getMessage('not-found')),
      );
    });
  });
}
