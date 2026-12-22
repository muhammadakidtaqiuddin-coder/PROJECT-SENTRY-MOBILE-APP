import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';

void main() {
  const testUid = 'test_user_002';
  const testSentryId = 'SNT-K7M9-X2P4-R8T6';
  const secondSentryId = 'SNT-ABCD-EFGH-JKLM';

  final addedAt = DateTime.utc(2026, 12, 1, 10);

  late Contact contact;
  late Map<String, dynamic> validData;

  setUp(() {
    contact = Contact(
      contactUid: testUid,
      sentryId: testSentryId,
      addedAt: addedAt,
    );

    validData = {
      'sentryId': testSentryId,
      'addedAt': Timestamp.fromDate(addedAt),
    };
  });

  group('Contact - Construction', () {
    test('CT-01: Creates contact with correct properties', () {
      expect(contact.contactUid, testUid);
      expect(contact.sentryId, testSentryId);
      expect(contact.addedAt, addedAt);
    });
  });

  group('Contact - Firestore deserialisation', () {
    test('CT-02: Deserialises a valid contact document', () {
      final result = Contact.fromFirestore(
        contactUid: testUid,
        data: validData,
      );

      expect(result, contact);
    });

    test('CT-03: Obtains UID from document identifier', () {
      final result = Contact.fromFirestore(
        contactUid: testUid,
        data: validData,
      );

      expect(validData.containsKey('contactUid'), isFalse);
      expect(result.contactUid, testUid);
    });

    test('CT-04: Rejects empty contact UID', () {
      expect(
        () => Contact.fromFirestore(contactUid: '', data: validData),
        throwsFormatException,
      );
    });

    test('CT-05: Rejects whitespace-only contact UID', () {
      expect(
        () => Contact.fromFirestore(contactUid: '   ', data: validData),
        throwsFormatException,
      );
    });

    test('CT-06: Rejects missing SENTRY identifier', () {
      validData.remove('sentryId');

      expect(
        () => Contact.fromFirestore(contactUid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('CT-07: Rejects null SENTRY identifier', () {
      validData['sentryId'] = null;

      expect(
        () => Contact.fromFirestore(contactUid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('CT-08: Rejects incorrect identifier data type', () {
      validData['sentryId'] = 123;

      expect(
        () => Contact.fromFirestore(contactUid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('CT-09: Rejects malformed SENTRY identifier', () {
      validData['sentryId'] = 'INVALID-ID';

      expect(
        () => Contact.fromFirestore(contactUid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('CT-10: Rejects lowercase SENTRY identifier', () {
      validData['sentryId'] = testSentryId.toLowerCase();

      expect(
        () => Contact.fromFirestore(contactUid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('CT-11: Rejects surrounding identifier whitespace', () {
      validData['sentryId'] = ' $testSentryId ';

      expect(
        () => Contact.fromFirestore(contactUid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('CT-12: Rejects missing creation timestamp', () {
      validData.remove('addedAt');

      expect(
        () => Contact.fromFirestore(contactUid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('CT-13: Rejects incorrect timestamp data type', () {
      validData['addedAt'] = 'invalid-timestamp';

      expect(
        () => Contact.fromFirestore(contactUid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('CT-14: Normalises timestamp to UTC', () {
      final result = Contact.fromFirestore(
        contactUid: testUid,
        data: validData,
      );

      expect(result.addedAt.isUtc, isTrue);
      expect(result.addedAt, addedAt);
    });
  });

  group('Contact - Firestore serialisation', () {
    test('CT-15: Serialises valid contact properties', () {
      final result = contact.toFirestore();

      expect(result['sentryId'], testSentryId);
      expect(result['addedAt'], Timestamp.fromDate(addedAt));
    });

    test('CT-16: Serialises only permitted fields', () {
      expect(
        contact.toFirestore().keys,
        unorderedEquals(['sentryId', 'addedAt']),
      );
    });

    test('CT-17: Does not duplicate contact UID', () {
      final result = contact.toFirestore();

      expect(result.containsKey('contactUid'), isFalse);
      expect(result.containsKey('uid'), isFalse);
    });

    test('CT-18: Does not duplicate private profile data', () {
      final result = contact.toFirestore();

      for (final field in [
        'displayName',
        'email',
        'password',
        'phoneNumber',
        'riskScore',
        'telemetry',
      ]) {
        expect(result.containsKey(field), isFalse);
      }
    });

    test('CT-19: Rejects invalid constructed contact UID', () {
      final invalidContact = Contact(
        contactUid: '',
        sentryId: testSentryId,
        addedAt: addedAt,
      );

      expect(invalidContact.toFirestore, throwsFormatException);
    });

    test('CT-20: Rejects invalid constructed SENTRY ID', () {
      final invalidContact = Contact(
        contactUid: testUid,
        sentryId: 'INVALID-ID',
        addedAt: addedAt,
      );

      expect(invalidContact.toFirestore, throwsFormatException);
    });
  });

  group('Contact - Directory identity matching', () {
    test('CT-21: Matches corresponding directory identity', () {
      final user = DirectoryUser(
        sentryId: testSentryId,
        uid: testUid,
        displayName: 'Test Contact',
        createdAt: addedAt,
      );

      expect(contact.matchesDirectoryUser(user), isTrue);
    });

    test('CT-22: Rejects mismatched directory UID', () {
      final user = DirectoryUser(
        sentryId: testSentryId,
        uid: 'different_user',
        displayName: 'Test Contact',
        createdAt: addedAt,
      );

      expect(contact.matchesDirectoryUser(user), isFalse);
    });

    test('CT-23: Rejects mismatched directory SENTRY ID', () {
      final user = DirectoryUser(
        sentryId: secondSentryId,
        uid: testUid,
        displayName: 'Test Contact',
        createdAt: addedAt,
      );

      expect(contact.matchesDirectoryUser(user), isFalse);
    });

    test('CT-24: Rejects completely different identity', () {
      final user = DirectoryUser(
        sentryId: secondSentryId,
        uid: 'different_user',
        displayName: 'Different Contact',
        createdAt: addedAt,
      );

      expect(contact.matchesDirectoryUser(user), isFalse);
    });

    test('CT-25: Display name changes preserve identity match', () {
      final user = DirectoryUser(
        sentryId: testSentryId,
        uid: testUid,
        displayName: 'Updated Contact Name',
        createdAt: addedAt,
      );

      expect(contact.matchesDirectoryUser(user), isTrue);
    });
  });

  group('Contact - Value equality', () {
    test('CT-26: Equivalent contacts are equal', () {
      final equivalentContact = Contact(
        contactUid: testUid,
        sentryId: testSentryId,
        addedAt: addedAt,
      );

      expect(contact, equivalentContact);
      expect(contact.hashCode, equivalentContact.hashCode);
    });

    test('CT-27: Different contact UIDs are unequal', () {
      final differentContact = Contact(
        contactUid: 'different_user',
        sentryId: testSentryId,
        addedAt: addedAt,
      );

      expect(contact, isNot(differentContact));
    });

    test('CT-28: Different SENTRY IDs are unequal', () {
      final differentContact = Contact(
        contactUid: testUid,
        sentryId: secondSentryId,
        addedAt: addedAt,
      );

      expect(contact, isNot(differentContact));
    });

    test('CT-29: Different creation timestamps are unequal', () {
      final differentContact = Contact(
        contactUid: testUid,
        sentryId: testSentryId,
        addedAt: addedAt.add(const Duration(seconds: 1)),
      );

      expect(contact, isNot(differentContact));
    });

    test('CT-30: Equivalent timestamp instants are equal', () {
      final equivalentContact = Contact(
        contactUid: testUid,
        sentryId: testSentryId,
        addedAt: addedAt.toLocal(),
      );

      expect(contact, equivalentContact);
      expect(contact.hashCode, equivalentContact.hashCode);
    });
  });

  group('Contact - Round-trip compatibility', () {
    test('CT-31: Preserves contact through round trip', () {
      final result = Contact.fromFirestore(
        contactUid: contact.contactUid,
        data: contact.toFirestore(),
      );

      expect(result, contact);
    });

    test('CT-32: Unexpected fields are not propagated', () {
      validData['displayName'] = 'Unexpected Name';
      validData['email'] = 'private@example.com';
      validData['riskScore'] = 0.95;

      final result = Contact.fromFirestore(
        contactUid: testUid,
        data: validData,
      );

      expect(
        result.toFirestore().keys,
        unorderedEquals(['sentryId', 'addedAt']),
      );
    });
  });
}
