import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/utils/profile_error_mapper.dart';
import 'package:project_sentry_mobile_app/models/profile_result.dart';
import 'package:project_sentry_mobile_app/models/user_profile.dart';
import 'package:project_sentry_mobile_app/services/user_profile_service.dart';

// ==========================================
// FAKE PROFILE SERVICE
// ==========================================

class FakeUserProfileService implements UserProfileService {
  final Map<String, UserProfile> _profiles = {};

  final StreamController<ProfileResult> _controller =
      StreamController<ProfileResult>.broadcast();

  String? currentUid = 'test_user_001';

  bool simulateNetworkFailure = false;

  // ========================================
  // INTERNAL HELPERS
  // ========================================

  ProfileResult _failure(String code) {
    return ProfileResult.failure(
      code: code,
      description: ProfileErrorMapper.getMessage(code),
    );
  }

  // ========================================
  // PROFILE RETRIEVAL
  // ========================================

  @override
  Future<ProfileResult> getProfile() async {
    final uid = currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    if (simulateNetworkFailure) {
      return _failure('unavailable');
    }

    return ProfileResult.success(profile: _profiles[uid]);
  }

  // ========================================
  // PROFILE CREATION
  // ========================================

  @override
  Future<ProfileResult> createProfile({required String displayName}) async {
    final uid = currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    if (!UserProfile.isValidDisplayName(displayName)) {
      return _failure('invalid-display-name');
    }

    if (simulateNetworkFailure) {
      return _failure('unavailable');
    }

    if (_profiles.containsKey(uid)) {
      return _failure('already-exists');
    }

    final timestamp = DateTime.utc(2026, 12, 18, 10);

    final profile = UserProfile(
      uid: uid,
      displayName: displayName.trim(),
      createdAt: timestamp,
      updatedAt: timestamp,
    );

    _profiles[uid] = profile;

    final result = ProfileResult.success(profile: profile);

    _controller.add(result);

    return result;
  }

  // ========================================
  // PROFILE UPDATE
  // ========================================

  @override
  Future<ProfileResult> updateProfile({required String displayName}) async {
    final uid = currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    if (!UserProfile.isValidDisplayName(displayName)) {
      return _failure('invalid-display-name');
    }

    if (simulateNetworkFailure) {
      return _failure('unavailable');
    }

    final existingProfile = _profiles[uid];

    if (existingProfile == null) {
      return _failure('not-found');
    }

    final updatedProfile = existingProfile.copyWith(
      displayName: displayName.trim(),
      updatedAt: existingProfile.updatedAt.add(const Duration(seconds: 1)),
    );

    _profiles[uid] = updatedProfile;

    final result = ProfileResult.success(profile: updatedProfile);

    _controller.add(result);

    return result;
  }

  // ========================================
  // REAL-TIME PROFILE OBSERVATION
  // ========================================

  @override
  Stream<ProfileResult> watchProfile() {
    final uid = currentUid;

    if (uid == null) {
      return Stream.value(_failure('unauthenticated'));
    }

    return Stream<ProfileResult>.multi((controller) {
      if (currentUid != uid) {
        controller.add(_failure('session-changed'));

        controller.close();

        return;
      }

      final subscription = _controller.stream.listen(
        (result) {
          // Prevent data from another account being
          // delivered through an existing subscription.
          if (currentUid != uid) {
            controller.add(_failure('session-changed'));

            return;
          }

          if (result.profile?.uid == uid) {
            controller.add(result);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          controller.addError(error, stackTrace);
        },
        onDone: () {
          controller.close();
        },
      );

      // Explicit cancellation prevents the observation
      // stream from remaining active during test cleanup.
      controller.onCancel = subscription.cancel;

      // Return the current profile state immediately
      // after establishing the subscription.
      if (simulateNetworkFailure) {
        controller.add(_failure('unavailable'));
      } else {
        controller.add(ProfileResult.success(profile: _profiles[uid]));
      }
    });
  }

  // ========================================
  // RESOURCE DISPOSAL
  // ========================================

  Future<void> dispose() async {
    await _controller.close();
  }
}

// ==========================================
// UNIT TESTS
// ==========================================

void main() {
  // ========================================
  // PROFILE RESULT TESTS
  // ========================================

  group('ProfileResult', () {
    test('Represents successful operation without profile', () {
      const result = ProfileResult.success();

      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.hasProfile, isFalse);
      expect(result.errorCode, isNull);
    });

    test('Represents successful operation with profile', () {
      final timestamp = DateTime.utc(2026, 12, 18);

      final profile = UserProfile(
        uid: 'test_user_001',
        displayName: 'Sentry User',
        createdAt: timestamp,
        updatedAt: timestamp,
      );

      final result = ProfileResult.success(profile: profile);

      expect(result.isSuccess, isTrue);
      expect(result.hasProfile, isTrue);
      expect(result.profile, profile);
    });

    test('Represents unsuccessful profile operation', () {
      const result = ProfileResult.failure(
        code: 'permission-denied',
        description: 'Access denied.',
      );

      expect(result.isSuccess, isFalse);
      expect(result.isFailure, isTrue);
      expect(result.hasProfile, isFalse);
      expect(result.profile, isNull);
      expect(result.errorCode, 'permission-denied');
    });
  });

  // ========================================
  // PROFILE ERROR MAPPER TESTS
  // ========================================

  group('ProfileErrorMapper', () {
    test('Maps unauthenticated error', () {
      expect(
        ProfileErrorMapper.getMessage('unauthenticated'),
        'Please sign in to continue.',
      );
    });

    test('Maps permission denied error', () {
      expect(
        ProfileErrorMapper.getMessage('permission-denied'),
        contains('permission'),
      );
    });

    test('Maps invalid display name error', () {
      expect(
        ProfileErrorMapper.getMessage('invalid-display-name'),
        contains('2 and 50'),
      );
    });

    test('Maps network errors consistently', () {
      expect(
        ProfileErrorMapper.getMessage('unavailable'),
        ProfileErrorMapper.getMessage('network-request-failed'),
      );
    });

    test('Maps malformed profile data error', () {
      expect(
        ProfileErrorMapper.getMessage('invalid-profile-data'),
        'Your profile could not be loaded correctly.',
      );
    });

    test('Returns safe fallback for unknown errors', () {
      expect(
        ProfileErrorMapper.getMessage('unexpected-internal-error'),
        'The profile operation could not be completed. '
        'Please try again.',
      );
    });
  });

  // ========================================
  // PROFILE SERVICE CONTRACT TESTS
  // ========================================

  group('UserProfileService contract', () {
    late FakeUserProfileService service;

    setUp(() {
      service = FakeUserProfileService();
    });

    tearDown(() async {
      await service.dispose();
    });

    // ======================================
    // TEST 01
    // ======================================

    test('Returns successful result for missing profile', () async {
      final result = await service.getProfile();

      expect(result.isSuccess, isTrue);
      expect(result.hasProfile, isFalse);
    });

    // ======================================
    // TEST 02
    // ======================================

    test('Creates profile for authenticated user', () async {
      final result = await service.createProfile(displayName: 'Sentry User');

      expect(result.isSuccess, isTrue);
      expect(result.hasProfile, isTrue);
      expect(result.profile?.uid, 'test_user_001');
      expect(result.profile?.displayName, 'Sentry User');
    });

    // ======================================
    // TEST 03
    // ======================================

    test('Retrieves previously created profile', () async {
      await service.createProfile(displayName: 'Sentry User');

      final result = await service.getProfile();

      expect(result.hasProfile, isTrue);
      expect(result.profile?.displayName, 'Sentry User');
    });

    // ======================================
    // TEST 04
    // ======================================

    test('Normalises display name before creation', () async {
      final result = await service.createProfile(
        displayName: '  Sentry User  ',
      );

      expect(result.profile?.displayName, 'Sentry User');
    });

    // ======================================
    // TEST 05
    // ======================================

    test('Rejects invalid display name', () async {
      final result = await service.createProfile(displayName: 'A');

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'invalid-display-name');
    });

    // ======================================
    // TEST 06
    // ======================================

    test('Prevents duplicate profile creation', () async {
      await service.createProfile(displayName: 'Original User');

      final result = await service.createProfile(
        displayName: 'Replacement User',
      );

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'already-exists');

      final storedProfile = await service.getProfile();

      expect(storedProfile.profile?.displayName, 'Original User');
    });

    // ======================================
    // TEST 07
    // ======================================

    test('Updates existing profile display name', () async {
      await service.createProfile(displayName: 'Original User');

      final result = await service.updateProfile(displayName: 'Updated User');

      expect(result.isSuccess, isTrue);
      expect(result.profile?.displayName, 'Updated User');
    });

    // ======================================
    // TEST 08
    // ======================================

    test('Preserves UID and creation timestamp', () async {
      final original = await service.createProfile(
        displayName: 'Original User',
      );

      final updated = await service.updateProfile(displayName: 'Updated User');

      expect(updated.profile?.uid, original.profile?.uid);

      expect(updated.profile?.createdAt, original.profile?.createdAt);

      expect(
        updated.profile!.updatedAt.isAfter(original.profile!.updatedAt),
        isTrue,
      );
    });

    // ======================================
    // TEST 09
    // ======================================

    test('Rejects updating nonexistent profile', () async {
      final result = await service.updateProfile(displayName: 'Updated User');

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'not-found');
    });

    // ======================================
    // TEST 10
    // ======================================

    test('Rejects invalid profile updates', () async {
      await service.createProfile(displayName: 'Original User');

      final result = await service.updateProfile(displayName: ' ');

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'invalid-display-name');
    });

    // ======================================
    // TEST 11
    // ======================================

    test('Rejects unauthenticated profile retrieval', () async {
      service.currentUid = null;

      final result = await service.getProfile();

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'unauthenticated');
    });

    // ======================================
    // TEST 12
    // ======================================

    test('Rejects unauthenticated profile creation', () async {
      service.currentUid = null;

      final result = await service.createProfile(displayName: 'Sentry User');

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'unauthenticated');
    });

    // ======================================
    // TEST 13
    // ======================================

    test('Rejects unauthenticated profile updates', () async {
      service.currentUid = null;

      final result = await service.updateProfile(displayName: 'Updated User');

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'unauthenticated');
    });

    // ======================================
    // TEST 14
    // ======================================

    test('Isolates profiles between different accounts', () async {
      await service.createProfile(displayName: 'Account A');

      service.currentUid = 'test_user_002';

      final missingProfile = await service.getProfile();

      expect(missingProfile.hasProfile, isFalse);

      await service.createProfile(displayName: 'Account B');

      final secondProfile = await service.getProfile();

      expect(secondProfile.profile?.displayName, 'Account B');

      service.currentUid = 'test_user_001';

      final firstProfile = await service.getProfile();

      expect(firstProfile.profile?.displayName, 'Account A');
    });

    // ======================================
    // TEST 15
    // ======================================

    test('Handles simulated network failure and recovery', () async {
      service.simulateNetworkFailure = true;

      final failedResult = await service.createProfile(
        displayName: 'Sentry User',
      );

      expect(failedResult.isFailure, isTrue);
      expect(failedResult.errorCode, 'unavailable');

      service.simulateNetworkFailure = false;

      final recoveredResult = await service.createProfile(
        displayName: 'Sentry User',
      );

      expect(recoveredResult.isSuccess, isTrue);
    });

    // ======================================
    // TEST 16
    // ======================================

    test('Returns existing profile through observation stream', () async {
      await service.createProfile(displayName: 'Sentry User');

      final result = await service.watchProfile().first;

      expect(result.hasProfile, isTrue);
      expect(result.profile?.displayName, 'Sentry User');
    });

    // ======================================
    // TEST 17
    // ======================================

    test('Rejects unauthenticated profile observation', () async {
      service.currentUid = null;

      final result = await service.watchProfile().first;

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'unauthenticated');
    });
  });
}
