import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';

void main() {
  final timestamp = DateTime.utc(2026, 12, 1, 10);

  final contact = Contact(
    contactUid: 'test_user_002',
    sentryId: 'SNT-K7M9-X2P4-R8T6',
    addedAt: timestamp,
  );

  final directoryUser = DirectoryUser(
    uid: contact.contactUid,
    sentryId: contact.sentryId,
    displayName: 'Test Contact',
    createdAt: timestamp,
  );

  group('ContactResult - Success results', () {
    test('CR-01: Creates successful operation result', () {
      const result = ContactResult<String>.success(data: 'success');

      expect(result.isSuccess, isTrue);
    });

    test('CR-02: Successful result is not a failure', () {
      const result = ContactResult<String>.success();

      expect(result.isFailure, isFalse);
    });

    test('CR-03: Successful result has no error code', () {
      const result = ContactResult<String>.success();

      expect(result.errorCode, isNull);
    });

    test('CR-04: Preserves successful operation message', () {
      const result = ContactResult<String>.success(
        message: 'Operation successful.',
      );

      expect(result.message, 'Operation successful.');
    });

    test('CR-05: Successful result supports absent message', () {
      const result = ContactResult<String>.success();

      expect(result.message, isNull);
    });

    test('CR-06: Successful result supports absent data', () {
      const result = ContactResult<String>.success();

      expect(result.data, isNull);
      expect(result.hasData, isFalse);
    });
  });

  group('ContactResult - Failure results', () {
    test('CR-07: Creates failed operation result', () {
      const result = ContactResult<Contact>.failure(
        code: 'permission-denied',
        description: 'Access denied.',
      );

      expect(result.isSuccess, isFalse);
    });

    test('CR-08: Failed result reports failure status', () {
      const result = ContactResult<Contact>.failure(
        code: 'not-found',
        description: 'Contact not found.',
      );

      expect(result.isFailure, isTrue);
    });

    test('CR-09: Failed result preserves error code', () {
      const result = ContactResult<Contact>.failure(
        code: 'already-exists',
        description: 'Contact already exists.',
      );

      expect(result.errorCode, 'already-exists');
    });

    test('CR-10: Failed result preserves error message', () {
      const result = ContactResult<Contact>.failure(
        code: 'invalid-sentry-id',
        description: 'Invalid SENTRY identifier.',
      );

      expect(result.message, 'Invalid SENTRY identifier.');
    });

    test('CR-11: Failed result contains no data', () {
      const result = ContactResult<Contact>.failure(
        code: 'unavailable',
        description: 'Service unavailable.',
      );

      expect(result.data, isNull);
      expect(result.hasData, isFalse);
    });
  });

  group('ContactResult - Generic payload support', () {
    test('CR-12: Supports directory discovery payload', () {
      final result = ContactResult<DirectoryUser>.success(data: directoryUser);

      expect(result.data, directoryUser);
      expect(result.hasData, isTrue);
    });

    test('CR-13: Supports saved contact payload', () {
      final result = ContactResult<Contact>.success(data: contact);

      expect(result.data, contact);
      expect(result.hasData, isTrue);
    });

    test('CR-14: Supports contact collection payload', () {
      final result = ContactResult<List<Contact>>.success(data: [contact]);

      expect(result.data, [contact]);
      expect(result.hasData, isTrue);
    });

    test('CR-15: Empty contact list is valid result data', () {
      const result = ContactResult<List<Contact>>.success(data: []);

      expect(result.isSuccess, isTrue);
      expect(result.data, isEmpty);
      expect(result.hasData, isTrue);
    });

    test('CR-16: Supports successful void operation', () {
      const result = ContactResult<void>.success(message: 'Contact removed.');

      expect(result.isSuccess, isTrue);
      expect(result.hasData, isFalse);
      expect(result.message, 'Contact removed.');
    });

    test('CR-17: Supports failed void operation', () {
      const result = ContactResult<void>.failure(
        code: 'permission-denied',
        description: 'Contact removal denied.',
      );

      expect(result.isFailure, isTrue);
      expect(result.hasData, isFalse);
      expect(result.errorCode, 'permission-denied');
    });

    test('CR-18: False boolean remains valid result data', () {
      const result = ContactResult<bool>.success(data: false);

      expect(result.data, isFalse);
      expect(result.hasData, isTrue);
    });

    test('CR-19: Zero remains valid result data', () {
      const result = ContactResult<int>.success(data: 0);

      expect(result.data, 0);
      expect(result.hasData, isTrue);
    });

    test('CR-20: Empty string remains valid result data', () {
      const result = ContactResult<String>.success(data: '');

      expect(result.data, isEmpty);
      expect(result.hasData, isTrue);
    });
  });
}
