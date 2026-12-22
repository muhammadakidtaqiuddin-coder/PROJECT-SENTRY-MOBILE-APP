import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/user_profile.dart';

void main() {
  const testUid = 'test_user_001';
  const testName = 'Sentry Test User';

  final createdAt = DateTime.utc(2026, 12, 1, 10);
  final updatedAt = DateTime.utc(2026, 12, 2, 10);

  late UserProfile profile;
  late Map<String, dynamic> validData;

  setUp(() {
    profile = UserProfile(
      uid: testUid,
      displayName: testName,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );

    validData = {
      'displayName': testName,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  });

  group('UserProfile model', () {
    // ======================================
    // TEST 01
    // ======================================

    test('Creates profile with correct properties', () {
      expect(profile.uid, testUid);
      expect(profile.displayName, testName);
      expect(profile.createdAt, createdAt);
      expect(profile.updatedAt, updatedAt);
    });

    // ======================================
    // TEST 02
    // ======================================

    test('Converts Firestore document into profile', () {
      final result = UserProfile.fromFirestore(uid: testUid, data: validData);

      expect(result, profile);
    });

    // ======================================
    // TEST 03
    // ======================================

    test('Converts profile into Firestore document', () {
      final result = profile.toFirestore();

      expect(result['displayName'], testName);

      expect(result['createdAt'], Timestamp.fromDate(createdAt));

      expect(result['updatedAt'], Timestamp.fromDate(updatedAt));
    });

    // ======================================
    // TEST 04
    // ======================================

    test('Firestore document contains only allowed fields', () {
      final result = profile.toFirestore();

      expect(
        result.keys,
        unorderedEquals(['displayName', 'createdAt', 'updatedAt']),
      );
    });

    // ======================================
    // TEST 05
    // ======================================

    test('Rejects empty UID', () {
      expect(
        () => UserProfile.fromFirestore(uid: '', data: validData),
        throwsFormatException,
      );
    });

    // ======================================
    // TEST 06
    // ======================================

    test('Rejects missing display name', () {
      validData.remove('displayName');

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    // ======================================
    // TEST 07
    // ======================================

    test('Rejects incorrect display name type', () {
      validData['displayName'] = 123;

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    // ======================================
    // TEST 08
    // ======================================

    test('Rejects invalid creation timestamp', () {
      validData['createdAt'] = 'invalid-timestamp';

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    // ======================================
    // TEST 09
    // ======================================

    test('Rejects missing update timestamp', () {
      validData.remove('updatedAt');

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    // ======================================
    // TEST 10
    // ======================================

    test('Validates display name length boundaries', () {
      final maximumName = List.filled(50, 'A').join();
      final excessiveName = List.filled(51, 'A').join();

      expect(UserProfile.isValidDisplayName('AB'), isTrue);

      expect(UserProfile.isValidDisplayName(maximumName), isTrue);

      expect(UserProfile.isValidDisplayName('A'), isFalse);

      expect(UserProfile.isValidDisplayName(excessiveName), isFalse);

      expect(UserProfile.isValidDisplayName('   '), isFalse);
    });

    // ======================================
    // TEST 11
    // ======================================

    test('Normalises surrounding display name whitespace', () {
      validData['displayName'] = '  Sentry Test User  ';

      final result = UserProfile.fromFirestore(uid: testUid, data: validData);

      expect(result.displayName, testName);
    });

    // ======================================
    // TEST 12
    // ======================================

    test('Updates profile without modifying original object', () {
      final result = profile.copyWith(displayName: 'Updated User');

      expect(result.displayName, 'Updated User');
      expect(profile.displayName, testName);
    });

    // ======================================
    // TEST 13
    // ======================================

    test('Preserves UID and creation timestamp in copyWith', () {
      final newTimestamp = DateTime.utc(2026, 12, 3, 10);

      final result = profile.copyWith(
        displayName: 'Updated User',
        updatedAt: newTimestamp,
      );

      expect(result.uid, testUid);
      expect(result.createdAt, createdAt);
      expect(result.updatedAt, newTimestamp);
    });

    // ======================================
    // TEST 14
    // ======================================

    test('Equivalent profiles have equal values and hash codes', () {
      final equivalentProfile = UserProfile(
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

      expect(profile, equivalentProfile);

      expect(profile.hashCode, equivalentProfile.hashCode);

      expect(profile.copyWith(displayName: 'Different User'), isNot(profile));
    });

    // ======================================
    // TEST 15
    // ======================================

    test('Rejects update timestamp before creation timestamp', () {
      validData['updatedAt'] = Timestamp.fromDate(
        createdAt.subtract(const Duration(days: 1)),
      );

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    // ======================================
    // TEST 16
    // ======================================

    test('Preserves profile through serialisation round trip', () {
      final firestoreData = profile.toFirestore();

      final restoredProfile = UserProfile.fromFirestore(
        uid: profile.uid,
        data: firestoreData,
      );

      expect(restoredProfile, profile);
    });
  });

  group('UserProfile - SENTRY identity extension', () {
    const validSentryId = 'SNT-K7M9-X2P4-R8T6';
    const secondSentryId = 'SNT-ABCD-EFGH-JKLM';

    late UserProfile registeredProfile;

    setUp(() {
      registeredProfile = UserProfile(
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
        updatedAt: updatedAt,
        sentryId: validSentryId,
      );
    });

    test('UP-S01: Legacy constructor remains compatible', () {
      expect(profile.sentryId, isNull);
      expect(profile.uid, testUid);
      expect(profile.displayName, testName);
    });

    test('UP-S02: Legacy profile has no SENTRY identity', () {
      expect(profile.hasSentryId, isFalse);
    });

    test('UP-S03: Legacy profile requires migration', () {
      expect(profile.requiresSentryIdMigration, isTrue);
    });

    test('UP-S04: Creates profile with a valid SENTRY ID', () {
      expect(registeredProfile.sentryId, validSentryId);
    });

    test('UP-S05: Registered profile has a SENTRY ID', () {
      expect(registeredProfile.hasSentryId, isTrue);
    });

    test('UP-S06: Registered profile requires no migration', () {
      expect(registeredProfile.requiresSentryIdMigration, isFalse);
    });

    test('UP-S07: Deserialises a legacy Firestore profile', () {
      final result = UserProfile.fromFirestore(uid: testUid, data: validData);

      expect(result.sentryId, isNull);
      expect(result.requiresSentryIdMigration, isTrue);
    });

    test('UP-S08: Deserialises a registered Firestore profile', () {
      validData['sentryId'] = validSentryId;

      final result = UserProfile.fromFirestore(uid: testUid, data: validData);

      expect(result, registeredProfile);
      expect(result.hasSentryId, isTrue);
    });

    test('UP-S09: Rejects an explicitly null stored identifier', () {
      validData['sentryId'] = null;

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('UP-S10: Rejects an empty stored identifier', () {
      validData['sentryId'] = '';

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('UP-S11: Rejects an incorrect identifier data type', () {
      validData['sentryId'] = 123456;

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('UP-S12: Rejects a malformed stored identifier', () {
      validData['sentryId'] = 'INVALID-ID';

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('UP-S13: Rejects lowercase stored identifiers', () {
      validData['sentryId'] = validSentryId.toLowerCase();

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('UP-S14: Rejects surrounding identifier whitespace', () {
      validData['sentryId'] = ' $validSentryId ';

      expect(
        () => UserProfile.fromFirestore(uid: testUid, data: validData),
        throwsFormatException,
      );
    });

    test('UP-S15: Rejects prohibited identifier characters', () {
      for (final character in ['I', 'O', '0', '1']) {
        validData['sentryId'] = 'SNT-K7M$character-X2P4-R8T6';

        expect(
          () => UserProfile.fromFirestore(uid: testUid, data: validData),
          throwsFormatException,
        );
      }
    });

    test('UP-S16: Legacy serialisation omits the SENTRY ID', () {
      final result = profile.toFirestore();

      expect(result.containsKey('sentryId'), isFalse);

      expect(
        result.keys,
        unorderedEquals(['displayName', 'createdAt', 'updatedAt']),
      );
    });

    test('UP-S17: Registered serialisation includes SENTRY ID', () {
      final result = registeredProfile.toFirestore();

      expect(result['sentryId'], validSentryId);
    });

    test('UP-S18: Registered profile contains only allowed fields', () {
      final result = registeredProfile.toFirestore();

      expect(
        result.keys,
        unorderedEquals(['displayName', 'createdAt', 'updatedAt', 'sentryId']),
      );
    });

    test('UP-S19: Serialisation does not expose UID as a field', () {
      final result = registeredProfile.toFirestore();

      expect(result.containsKey('uid'), isFalse);
    });

    test('UP-S20: Serialisation rejects invalid constructed IDs', () {
      final invalidProfile = UserProfile(
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
        updatedAt: updatedAt,
        sentryId: 'INVALID-ID',
      );

      expect(invalidProfile.toFirestore, throwsFormatException);
    });

    test('UP-S21: copyWith preserves the registered SENTRY ID', () {
      final result = registeredProfile.copyWith(displayName: 'Updated User');

      expect(result.sentryId, validSentryId);
      expect(result.displayName, 'Updated User');
      expect(registeredProfile.displayName, testName);
    });

    test('UP-S22: copyWith preserves legacy identity status', () {
      final result = profile.copyWith(displayName: 'Updated User');

      expect(result.sentryId, isNull);
      expect(result.requiresSentryIdMigration, isTrue);
    });

    test('UP-S23: Timestamp modification preserves SENTRY ID', () {
      final newTimestamp = updatedAt.add(const Duration(days: 1));

      final result = registeredProfile.copyWith(updatedAt: newTimestamp);

      expect(result.sentryId, validSentryId);
      expect(result.updatedAt, newTimestamp);
      expect(result.createdAt, createdAt);
      expect(result.uid, testUid);
    });

    test('UP-S24: Equivalent registered profiles are equal', () {
      final equivalentProfile = UserProfile(
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
        updatedAt: updatedAt,
        sentryId: validSentryId,
      );

      expect(registeredProfile, equivalentProfile);
      expect(registeredProfile.hashCode, equivalentProfile.hashCode);
    });

    test('UP-S25: Different SENTRY IDs produce unequal profiles', () {
      final differentProfile = UserProfile(
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
        updatedAt: updatedAt,
        sentryId: secondSentryId,
      );

      expect(registeredProfile, isNot(differentProfile));
    });

    test('UP-S26: Legacy and registered profiles are unequal', () {
      expect(profile, isNot(registeredProfile));
    });

    test('UP-S27: Registered profile survives a round trip', () {
      final firestoreData = registeredProfile.toFirestore();

      final restoredProfile = UserProfile.fromFirestore(
        uid: registeredProfile.uid,
        data: firestoreData,
      );

      expect(restoredProfile, registeredProfile);
      expect(restoredProfile.sentryId, validSentryId);
    });

    test('UP-S28: Invalid constructed ID is not a valid identity', () {
      final invalidProfile = UserProfile(
        uid: testUid,
        displayName: testName,
        createdAt: createdAt,
        updatedAt: updatedAt,
        sentryId: 'INVALID-ID',
      );

      expect(invalidProfile.hasSentryId, isFalse);
      expect(invalidProfile.requiresSentryIdMigration, isFalse);
    });
  });
}
