import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/directory_user.dart';

void main() {
  const testSentryId = 'SNT-K7M9-X2P4-R8T6';
  const secondSentryId = 'SNT-ABCD-EFGH-JKLM';
  const testUid = 'test_user_001';
  const testName = 'Sentry Test User';

  final createdAt = DateTime.utc(2026, 12, 1, 10);

  late DirectoryUser directoryUser;
  late Map<String, dynamic> validData;

  setUp(() {
    directoryUser = DirectoryUser(
      sentryId: testSentryId,
      uid: testUid,
      displayName: testName,
      createdAt: createdAt,
    );

    validData = {
      'uid': testUid,
      'displayName': testName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  });

  group('DirectoryUser - Construction', () {
    test('DU-01: Creates directory user with correct properties', () {
      expect(directoryUser.sentryId, testSentryId);
      expect(directoryUser.uid, testUid);
      expect(directoryUser.displayName, testName);
      expect(directoryUser.createdAt, createdAt);
    });

    test('DU-02: Validates non-empty UID', () {
      expect(DirectoryUser.isValidUid(testUid), isTrue);
      expect(DirectoryUser.isValidUid(''), isFalse);
      expect(DirectoryUser.isValidUid('   '), isFalse);
    });

    test('DU-03: Validates display name boundaries', () {
      expect(DirectoryUser.isValidDisplayName('AB'), isTrue);

      expect(
        DirectoryUser.isValidDisplayName(List.filled(50, 'A').join()),
        isTrue,
      );

      expect(DirectoryUser.isValidDisplayName('A'), isFalse);

      expect(
        DirectoryUser.isValidDisplayName(List.filled(51, 'A').join()),
        isFalse,
      );

      expect(DirectoryUser.isValidDisplayName('   '), isFalse);
    });
  });

  group('DirectoryUser - Firestore deserialisation', () {
    test('DU-04: Deserialises a valid directory document', () {
      final result = DirectoryUser.fromFirestore(
        sentryId: testSentryId,
        data: validData,
      );

      expect(result, directoryUser);
    });

    test('DU-05: Obtains SENTRY ID from document identifier', () {
      final result = DirectoryUser.fromFirestore(
        sentryId: testSentryId,
        data: validData,
      );

      expect(validData.containsKey('sentryId'), isFalse);
      expect(result.sentryId, testSentryId);
    });

    test('DU-06: Rejects malformed SENTRY identifier', () {
      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: 'INVALID-ID',
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-07: Rejects lowercase SENTRY identifier', () {
      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId.toLowerCase(),
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-08: Rejects missing UID', () {
      validData.remove('uid');

      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId,
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-09: Rejects incorrect UID data type', () {
      validData['uid'] = 123;

      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId,
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-10: Rejects empty UID', () {
      validData['uid'] = '';

      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId,
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-11: Rejects whitespace-only UID', () {
      validData['uid'] = '   ';

      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId,
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-12: Rejects missing display name', () {
      validData.remove('displayName');

      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId,
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-13: Rejects incorrect display name data type', () {
      validData['displayName'] = 123;

      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId,
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-14: Rejects invalid display name length', () {
      for (final name in ['', 'A', '   ', List.filled(51, 'A').join()]) {
        validData['displayName'] = name;

        expect(
          () => DirectoryUser.fromFirestore(
            sentryId: testSentryId,
            data: validData,
          ),
          throwsFormatException,
        );
      }
    });

    test('DU-15: Normalises surrounding display name whitespace', () {
      validData['displayName'] = '  $testName  ';

      final result = DirectoryUser.fromFirestore(
        sentryId: testSentryId,
        data: validData,
      );

      expect(result.displayName, testName);
    });

    test('DU-16: Rejects missing creation timestamp', () {
      validData.remove('createdAt');

      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId,
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-17: Rejects incorrect timestamp data type', () {
      validData['createdAt'] = 'invalid-timestamp';

      expect(
        () => DirectoryUser.fromFirestore(
          sentryId: testSentryId,
          data: validData,
        ),
        throwsFormatException,
      );
    });

    test('DU-18: Normalises creation timestamp to UTC', () {
      final result = DirectoryUser.fromFirestore(
        sentryId: testSentryId,
        data: validData,
      );

      expect(result.createdAt.isUtc, isTrue);
      expect(result.createdAt, createdAt);
    });
  });

  group('DirectoryUser - Firestore serialisation', () {
    test('DU-19: Serialises a valid directory user', () {
      final result = directoryUser.toFirestore();

      expect(result['uid'], testUid);
      expect(result['displayName'], testName);

      expect(result['createdAt'], Timestamp.fromDate(createdAt));
    });

    test('DU-20: Serialises only allowed directory fields', () {
      final result = directoryUser.toFirestore();

      expect(result.keys, unorderedEquals(['uid', 'displayName', 'createdAt']));
    });

    test('DU-21: Omits SENTRY ID from stored document fields', () {
      final result = directoryUser.toFirestore();

      expect(result.containsKey('sentryId'), isFalse);
    });

    test('DU-22: Does not serialise private profile information', () {
      final result = directoryUser.toFirestore();

      for (final field in [
        'email',
        'password',
        'phoneNumber',
        'updatedAt',
        'riskScore',
        'telemetry',
      ]) {
        expect(result.containsKey(field), isFalse);
      }
    });

    test('DU-23: Rejects invalid constructed SENTRY ID', () {
      final invalidUser = DirectoryUser(
        sentryId: 'INVALID-ID',
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
      );

      expect(invalidUser.toFirestore, throwsFormatException);
    });

    test('DU-24: Rejects invalid constructed UID', () {
      final invalidUser = DirectoryUser(
        sentryId: testSentryId,
        uid: '',
        displayName: testName,
        createdAt: createdAt,
      );

      expect(invalidUser.toFirestore, throwsFormatException);
    });

    test('DU-25: Rejects invalid constructed display name', () {
      final invalidUser = DirectoryUser(
        sentryId: testSentryId,
        uid: testUid,
        displayName: 'A',
        createdAt: createdAt,
      );

      expect(invalidUser.toFirestore, throwsFormatException);
    });

    test('DU-26: Normalises display name during serialisation', () {
      final user = DirectoryUser(
        sentryId: testSentryId,
        uid: testUid,
        displayName: '  $testName  ',
        createdAt: createdAt,
      );

      expect(user.toFirestore()['displayName'], testName);
    });
  });

  group('DirectoryUser - Value equality', () {
    test('DU-27: Equivalent directory users are equal', () {
      final equivalentUser = DirectoryUser(
        sentryId: testSentryId,
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
      );

      expect(directoryUser, equivalentUser);

      expect(directoryUser.hashCode, equivalentUser.hashCode);
    });

    test('DU-28: Different SENTRY IDs produce unequal users', () {
      final differentUser = DirectoryUser(
        sentryId: secondSentryId,
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
      );

      expect(directoryUser, isNot(differentUser));
    });

    test('DU-29: Different UIDs produce unequal users', () {
      final differentUser = DirectoryUser(
        sentryId: testSentryId,
        uid: 'test_user_002',
        displayName: testName,
        createdAt: createdAt,
      );

      expect(directoryUser, isNot(differentUser));
    });

    test('DU-30: Different display names produce unequal users', () {
      final differentUser = DirectoryUser(
        sentryId: testSentryId,
        uid: testUid,
        displayName: 'Different User',
        createdAt: createdAt,
      );

      expect(directoryUser, isNot(differentUser));
    });

    test('DU-31: Different timestamps produce unequal users', () {
      final differentUser = DirectoryUser(
        sentryId: testSentryId,
        uid: testUid,
        displayName: testName,
        createdAt: createdAt.add(const Duration(seconds: 1)),
      );

      expect(directoryUser, isNot(differentUser));
    });

    test('DU-32: Equivalent timestamp instants preserve equality', () {
      final equivalentUser = DirectoryUser(
        sentryId: testSentryId,
        uid: testUid,
        displayName: testName,
        createdAt: createdAt.toLocal(),
      );

      expect(directoryUser, equivalentUser);

      expect(directoryUser.hashCode, equivalentUser.hashCode);
    });
  });

  group('DirectoryUser - Round-trip compatibility', () {
    test('DU-33: Preserves directory user through round trip', () {
      final firestoreData = directoryUser.toFirestore();

      final restoredUser = DirectoryUser.fromFirestore(
        sentryId: directoryUser.sentryId,
        data: firestoreData,
      );

      expect(restoredUser, directoryUser);
    });

    test('DU-34: Unexpected fields are not propagated', () {
      validData['email'] = 'private@example.com';
      validData['riskScore'] = 0.95;

      final result = DirectoryUser.fromFirestore(
        sentryId: testSentryId,
        data: validData,
      );

      final serialisedData = result.toFirestore();

      expect(serialisedData.containsKey('email'), isFalse);
      expect(serialisedData.containsKey('riskScore'), isFalse);

      expect(
        serialisedData.keys,
        unorderedEquals(['uid', 'displayName', 'createdAt']),
      );
    });
  });
}
