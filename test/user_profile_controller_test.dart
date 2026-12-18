import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/profile_result.dart';
import 'package:project_sentry_mobile_app/models/user_profile.dart';
import 'package:project_sentry_mobile_app/providers/user_profile_controller.dart';

import 'user_profile_service_test.dart' show FakeUserProfileService;

// ==========================================
// CONTROLLER TEST SERVICE
// ==========================================

class ControllerTestProfileService extends FakeUserProfileService {
  int retrievalRequests = 0;

  int creationRequests = 0;

  int updateRequests = 0;

  Completer<ProfileResult>? pendingRetrieval;

  Completer<ProfileResult>? pendingCreation;

  bool throwOnRetrieval = false;

  @override
  Future<ProfileResult> getProfile() async {
    retrievalRequests++;

    if (throwOnRetrieval) {
      throw StateError('Simulated retrieval failure.');
    }

    final pending = pendingRetrieval;

    if (pending != null) {
      return pending.future;
    }

    return super.getProfile();
  }

  @override
  Future<ProfileResult> createProfile({required String displayName}) async {
    creationRequests++;

    final pending = pendingCreation;

    if (pending != null) {
      return pending.future;
    }

    return super.createProfile(displayName: displayName);
  }

  @override
  Future<ProfileResult> updateProfile({required String displayName}) async {
    updateRequests++;

    return super.updateProfile(displayName: displayName);
  }
}

// ==========================================
// TEST HELPERS
// ==========================================

UserProfile createTestProfile({
  required String uid,
  required String displayName,
}) {
  final timestamp = DateTime.utc(2026, 12, 18);

  return UserProfile(
    uid: uid,
    displayName: displayName,
    createdAt: timestamp,
    updatedAt: timestamp,
  );
}

Future<void> flushEvents() async {
  await Future<void>.delayed(Duration.zero);
}

// ==========================================
// CONTROLLER TESTS
// ==========================================

void main() {
  const firstUid = 'test_user_001';
  const secondUid = 'test_user_002';

  late ControllerTestProfileService service;

  late UserProfileController controller;

  setUp(() {
    service = ControllerTestProfileService();

    controller = UserProfileController(service: service);
  });

  tearDown(() async {
    await controller.clearSession();

    controller.dispose();

    await service.dispose();
  });

  group('UserProfileController', () {
    // ======================================
    // TEST 01
    // ======================================

    test('Starts with inactive profile state', () {
      expect(controller.status, UserProfileStatus.inactive);

      expect(controller.profile, isNull);
      expect(controller.activeUid, isNull);
      expect(controller.isLoading, isFalse);
      expect(controller.hasProfile, isFalse);
    });

    // ======================================
    // TEST 02
    // ======================================

    test('Detects missing profile after activation', () async {
      await controller.activateSession(firstUid);

      expect(controller.status, UserProfileStatus.missing);

      expect(controller.requiresProfileSetup, isTrue);

      expect(controller.activeUid, firstUid);
    });

    // ======================================
    // TEST 03
    // ======================================

    test('Loads existing profile after activation', () async {
      await service.createProfile(displayName: 'Existing User');

      await controller.activateSession(firstUid);

      expect(controller.status, UserProfileStatus.available);

      expect(controller.hasProfile, isTrue);

      expect(controller.profile?.displayName, 'Existing User');
    });

    // ======================================
    // TEST 04
    // ======================================

    test('Creates profile after first-time setup', () async {
      await controller.activateSession(firstUid);

      final result = await controller.createProfile(displayName: 'New User');

      expect(result.isSuccess, isTrue);
      expect(controller.hasProfile, isTrue);

      expect(controller.profile?.displayName, 'New User');
    });

    // ======================================
    // TEST 05
    // ======================================

    test('Rejects invalid display name', () async {
      await controller.activateSession(firstUid);

      final result = await controller.createProfile(displayName: 'A');

      expect(result.isFailure, isTrue);

      expect(result.errorCode, 'invalid-display-name');

      expect(controller.requiresProfileSetup, isTrue);
      expect(service.creationRequests, 0);
    });

    // ======================================
    // TEST 06
    // ======================================

    test('Normalises surrounding name whitespace', () async {
      await controller.activateSession(firstUid);

      await controller.createProfile(displayName: '  Sentry User  ');

      expect(controller.profile?.displayName, 'Sentry User');
    });

    // ======================================
    // TEST 07
    // ======================================

    test('Rejects creation when profile already exists', () async {
      await controller.activateSession(firstUid);

      await controller.createProfile(displayName: 'Original User');

      final result = await controller.createProfile(
        displayName: 'Replacement User',
      );

      expect(result.isFailure, isTrue);

      expect(result.errorCode, 'already-exists');

      expect(controller.profile?.displayName, 'Original User');
    });

    // ======================================
    // TEST 08
    // ======================================

    test('Updates existing profile successfully', () async {
      await controller.activateSession(firstUid);

      await controller.createProfile(displayName: 'Original User');

      final result = await controller.updateProfile(
        displayName: 'Updated User',
      );

      expect(result.isSuccess, isTrue);

      expect(controller.profile?.displayName, 'Updated User');

      expect(controller.hasProfile, isTrue);
    });

    // ======================================
    // TEST 09
    // ======================================

    test('Rejects update when profile is missing', () async {
      await controller.activateSession(firstUid);

      final result = await controller.updateProfile(
        displayName: 'Updated User',
      );

      expect(result.isFailure, isTrue);

      expect(result.errorCode, 'not-found');
    });

    // ======================================
    // TEST 10
    // ======================================

    test('Rejects operations without active session', () async {
      final creation = await controller.createProfile(
        displayName: 'Sentry User',
      );

      final update = await controller.updateProfile(
        displayName: 'Updated User',
      );

      expect(creation.errorCode, 'unauthenticated');

      expect(update.errorCode, 'unauthenticated');
    });

    // ======================================
    // TEST 11
    // ======================================

    test('Handles profile retrieval failure', () async {
      service.simulateNetworkFailure = true;

      await controller.activateSession(firstUid);

      expect(controller.status, UserProfileStatus.unavailable);

      expect(controller.errorMessage, isNotNull);
      expect(controller.isLoading, isFalse);
    });

    // ======================================
    // TEST 12
    // ======================================

    test('Recovers from retrieval failure through refresh', () async {
      service.simulateNetworkFailure = true;

      await controller.activateSession(firstUid);

      service.simulateNetworkFailure = false;

      await controller.refreshProfile();

      expect(controller.status, UserProfileStatus.missing);

      expect(controller.errorMessage, isNull);
    });

    // ======================================
    // TEST 13
    // ======================================

    test('Preserves setup state after creation failure', () async {
      await controller.activateSession(firstUid);

      await flushEvents();

      service.simulateNetworkFailure = true;

      final result = await controller.createProfile(displayName: 'Sentry User');

      expect(result.isFailure, isTrue);
      expect(controller.requiresProfileSetup, isTrue);
      expect(controller.errorMessage, isNotNull);
    });

    // ======================================
    // TEST 14
    // ======================================

    test('Preserves existing profile after update failure', () async {
      await controller.activateSession(firstUid);

      await controller.createProfile(displayName: 'Original User');

      await flushEvents();

      service.simulateNetworkFailure = true;

      final result = await controller.updateProfile(
        displayName: 'Updated User',
      );

      expect(result.isFailure, isTrue);
      expect(controller.hasProfile, isTrue);

      expect(controller.profile?.displayName, 'Original User');
    });

    // ======================================
    // TEST 15
    // ======================================

    test('Prevents overlapping creation requests', () async {
      await controller.activateSession(firstUid);

      await flushEvents();

      final completer = Completer<ProfileResult>();

      service.pendingCreation = completer;

      final firstRequest = controller.createProfile(displayName: 'First User');

      expect(controller.isLoading, isTrue);

      final secondRequest = await controller.createProfile(
        displayName: 'Second User',
      );

      expect(secondRequest.errorCode, 'operation-in-progress');

      expect(service.creationRequests, 1);

      completer.complete(
        ProfileResult.success(
          profile: createTestProfile(uid: firstUid, displayName: 'First User'),
        ),
      );

      await firstRequest;

      expect(controller.isLoading, isFalse);

      expect(controller.profile?.displayName, 'First User');
    });

    // ======================================
    // TEST 16
    // ======================================

    test('Clears all profile state on logout', () async {
      await controller.activateSession(firstUid);

      await controller.createProfile(displayName: 'Sentry User');

      await controller.clearSession();

      expect(controller.status, UserProfileStatus.inactive);

      expect(controller.profile, isNull);
      expect(controller.activeUid, isNull);
      expect(controller.lastResult, isNull);
      expect(controller.isLoading, isFalse);
    });

    // ======================================
    // TEST 17
    // ======================================

    test('Isolates profile state during account switching', () async {
      await controller.activateSession(firstUid);

      await controller.createProfile(displayName: 'Account A');

      await controller.clearSession();

      service.currentUid = secondUid;

      await controller.activateSession(secondUid);

      expect(controller.profile, isNull);
      expect(controller.requiresProfileSetup, isTrue);

      await controller.createProfile(displayName: 'Account B');

      expect(controller.activeUid, secondUid);

      expect(controller.profile?.displayName, 'Account B');
    });

    // ======================================
    // TEST 18
    // ======================================

    test('Discards delayed retrieval after logout', () async {
      final completer = Completer<ProfileResult>();

      service.pendingRetrieval = completer;

      final activation = controller.activateSession(firstUid);

      await flushEvents();

      await controller.clearSession();

      completer.complete(
        ProfileResult.success(
          profile: createTestProfile(
            uid: firstUid,
            displayName: 'Previous Account',
          ),
        ),
      );

      await activation;

      expect(controller.status, UserProfileStatus.inactive);

      expect(controller.profile, isNull);
    });

    // ======================================
    // TEST 19
    // ======================================

    test('Discards delayed creation after session change', () async {
      await controller.activateSession(firstUid);

      await flushEvents();

      final completer = Completer<ProfileResult>();

      service.pendingCreation = completer;

      final creation = controller.createProfile(
        displayName: 'Previous Account',
      );

      await controller.clearSession();

      service.currentUid = secondUid;

      await controller.activateSession(secondUid);

      completer.complete(
        ProfileResult.success(
          profile: createTestProfile(
            uid: firstUid,
            displayName: 'Previous Account',
          ),
        ),
      );

      final result = await creation;

      expect(result.errorCode, 'session-changed');
      expect(controller.activeUid, secondUid);
      expect(controller.profile, isNull);
    });

    // ======================================
    // TEST 20
    // ======================================

    test('Rejects profile belonging to different UID', () async {
      final completer = Completer<ProfileResult>();

      service.pendingRetrieval = completer;

      final activation = controller.activateSession(firstUid);

      await flushEvents();

      completer.complete(
        ProfileResult.success(
          profile: createTestProfile(
            uid: secondUid,
            displayName: 'Unexpected Account',
          ),
        ),
      );

      await activation;

      expect(controller.profile, isNull);

      expect(controller.status, UserProfileStatus.unavailable);

      expect(controller.lastResult?.errorCode, 'session-changed');
    });

    // ======================================
    // TEST 21
    // ======================================

    test('Converts unexpected service exceptions into errors', () async {
      service.throwOnRetrieval = true;

      await controller.activateSession(firstUid);

      expect(controller.isUnavailable, isTrue);

      expect(controller.lastResult?.errorCode, 'unknown');
    });

    // ======================================
    // TEST 22
    // ======================================

    test('Clears displayed error messages', () async {
      await controller.activateSession(firstUid);

      await controller.createProfile(displayName: 'A');

      expect(controller.errorMessage, isNotNull);

      controller.clearError();

      expect(controller.errorMessage, isNull);
    });

    // ======================================
    // TEST 23
    // ======================================

    test('Notifies listeners when profile state changes', () async {
      int notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      await controller.activateSession(firstUid);

      expect(notifications, greaterThanOrEqualTo(2));
    });

    // ======================================
    // TEST 24
    // ======================================

    test('Receives external profile changes through stream', () async {
      await service.createProfile(displayName: 'Original User');

      await controller.activateSession(firstUid);

      await flushEvents();

      await service.updateProfile(displayName: 'Externally Updated User');

      await flushEvents();

      expect(controller.profile?.displayName, 'Externally Updated User');
    });
  });
}
