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
}
