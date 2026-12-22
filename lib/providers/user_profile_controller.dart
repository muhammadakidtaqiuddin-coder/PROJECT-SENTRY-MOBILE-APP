import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/profile_error_mapper.dart';
import '../models/profile_result.dart';
import '../models/user_profile.dart';
import '../services/user_profile_service.dart';

// ==========================================
// PROFILE STATE
// ==========================================

enum UserProfileStatus { inactive, loading, missing, available, unavailable }

// ==========================================
// USER PROFILE CONTROLLER
// ==========================================

class UserProfileController extends ChangeNotifier {
  UserProfileController({required this.service});

  final UserProfileService service;

  // ========================================
  // INTERNAL STATE
  // ========================================

  UserProfileStatus _status = UserProfileStatus.inactive;

  UserProfile? _profile;

  ProfileResult? _lastResult;

  String? _activeUid;

  bool _isLoading = false;

  bool _isDisposed = false;

  int _sessionGeneration = 0;

  int _observationGeneration = 0;

  StreamSubscription<ProfileResult>? _profileSubscription;

  // ========================================
  // PUBLIC STATE
  // ========================================

  UserProfileStatus get status => _status;

  UserProfile? get profile => _profile;

  ProfileResult? get lastResult => _lastResult;

  String? get activeUid => _activeUid;

  bool get isLoading => _isLoading;

  bool get hasProfile =>
      _status == UserProfileStatus.available && _profile != null;

  bool get requiresProfileSetup => _status == UserProfileStatus.missing;

  bool get isUnavailable => _status == UserProfileStatus.unavailable;

  String? get errorMessage {
    final result = _lastResult;

    if (result == null || result.isSuccess) {
      return null;
    }

    return result.message;
  }

  // ========================================
  // INTERNAL HELPERS
  // ========================================

  ProfileResult _failure(String code) {
    return ProfileResult.failure(
      code: code,
      description: ProfileErrorMapper.getMessage(code),
    );
  }

  bool _isCurrentSession(int generation) {
    return !_isDisposed && generation == _sessionGeneration;
  }

  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> _cancelObservation() async {
    _observationGeneration++;

    final subscription = _profileSubscription;

    _profileSubscription = null;

    if (subscription != null) {
      await subscription.cancel();
    }
  }

  // ========================================
  // SESSION MANAGEMENT
  // ========================================

  Future<void> activateSession(String uid) async {
    if (_isDisposed || uid.trim().isEmpty) {
      return;
    }

    if (_activeUid == uid) {
      return;
    }

    final generation = ++_sessionGeneration;

    _activeUid = uid;
    _profile = null;
    _lastResult = null;
    _isLoading = true;
    _status = UserProfileStatus.loading;

    _notify();

    await _cancelObservation();

    if (!_isCurrentSession(generation)) {
      return;
    }

    if (_activeUid != uid) {
      return;
    }

    await _loadProfile(generation);
  }

  Future<void> clearSession() async {
    if (_isDisposed) {
      return;
    }

    _sessionGeneration++;

    _activeUid = null;
    _profile = null;
    _lastResult = null;
    _isLoading = false;
    _status = UserProfileStatus.inactive;

    _notify();

    await _cancelObservation();
  }

  // ========================================
  // PROFILE RESULT PROCESSING
  // ========================================

  ProfileResult _validateResult(ProfileResult result) {
    final returnedProfile = result.profile;

    if (returnedProfile != null && returnedProfile.uid != _activeUid) {
      return _failure('session-changed');
    }

    return result;
  }

  void _applyResult(
    ProfileResult result, {
    bool preserveExistingProfile = false,
  }) {
    _lastResult = result;

    if (result.isFailure) {
      if (preserveExistingProfile &&
          _profile != null &&
          result.errorCode != 'session-changed' &&
          result.errorCode != 'permission-denied' &&
          result.errorCode != 'unauthenticated' &&
          result.errorCode != 'identity-mismatch' &&
          result.errorCode != 'invalid-directory-data' &&
          result.errorCode != 'invalid-profile-data' &&
          result.errorCode != 'identity-allocation-failed') {
        _status = UserProfileStatus.available;

        return;
      }

      _profile = null;
      _status = UserProfileStatus.unavailable;

      return;
    }

    _profile = result.profile;

    _status = _profile == null
        ? UserProfileStatus.missing
        : UserProfileStatus.available;
  }

  // ========================================
  // PROFILE RETRIEVAL
  // ========================================

  Future<void> _loadProfile(int generation) async {
    ProfileResult result;

    try {
      result = await service.getProfile();
    } catch (_) {
      result = _failure('unknown');
    }

    if (!_isCurrentSession(generation)) {
      return;
    }

    result = _validateResult(result);

    _applyResult(result);

    _isLoading = false;

    _notify();

    if (result.isSuccess && _isCurrentSession(generation)) {
      _startObservation(generation);
    }
  }

  Future<void> refreshProfile() async {
    if (_isDisposed || _activeUid == null || _isLoading) {
      return;
    }

    final generation = _sessionGeneration;

    _isLoading = true;
    _lastResult = null;

    if (_profile == null) {
      _status = UserProfileStatus.loading;
    }

    _notify();

    await _cancelObservation();

    if (!_isCurrentSession(generation)) {
      return;
    }

    await _loadProfile(generation);
  }

  // ========================================
  // PROFILE CREATION
  // ========================================

  Future<ProfileResult> createProfile({required String displayName}) {
    return _executeMutation(
      displayName: displayName,
      requiredStatus: UserProfileStatus.missing,
      invalidStatusCode: 'already-exists',
      operation: service.createProfile,
    );
  }

  // ========================================
  // PROFILE UPDATE
  // ========================================

  Future<ProfileResult> updateProfile({required String displayName}) {
    return _executeMutation(
      displayName: displayName,
      requiredStatus: UserProfileStatus.available,
      invalidStatusCode: 'not-found',
      operation: service.updateProfile,
    );
  }

  // ========================================
  // MUTATION EXECUTION
  // ========================================

  Future<ProfileResult> _executeMutation({
    required String displayName,
    required UserProfileStatus requiredStatus,
    required String invalidStatusCode,
    required Future<ProfileResult> Function({required String displayName})
    operation,
  }) async {
    if (_isDisposed || _activeUid == null) {
      return _failure('unauthenticated');
    }

    if (_isLoading) {
      return _failure('operation-in-progress');
    }

    if (_status != requiredStatus) {
      return _failure(invalidStatusCode);
    }

    final normalisedName = displayName.trim();

    if (!UserProfile.isValidDisplayName(normalisedName)) {
      final result = _failure('invalid-display-name');

      _lastResult = result;

      _notify();

      return result;
    }

    final generation = _sessionGeneration;

    _isLoading = true;
    _lastResult = null;

    _notify();

    ProfileResult result;

    try {
      result = await operation(displayName: normalisedName);
    } catch (_) {
      result = _failure('unknown');
    }

    if (!_isCurrentSession(generation)) {
      return _failure('session-changed');
    }

    result = _validateResult(result);

    if (result.isSuccess) {
      _applyResult(result);
    } else {
      _lastResult = result;

      if (result.errorCode == 'session-changed' ||
          result.errorCode == 'unauthenticated' ||
          result.errorCode == 'permission-denied') {
        _profile = null;
        _status = UserProfileStatus.unavailable;
      }
    }

    _isLoading = false;

    _notify();

    return result;
  }

  // ========================================
  // REAL-TIME PROFILE OBSERVATION
  // ========================================

  void _startObservation(int generation) {
    if (!_isCurrentSession(generation) || _profileSubscription != null) {
      return;
    }

    final observation = ++_observationGeneration;

    _profileSubscription = service.watchProfile().listen(
      (result) {
        if (!_isCurrentSession(generation) ||
            observation != _observationGeneration) {
          return;
        }

        if (_isLoading) {
          return;
        }

        final validatedResult = _validateResult(result);

        // Preserve a user-facing operation error when
        // a successful background observation arrives.
        final previousError = _lastResult?.isFailure == true
            ? _lastResult
            : null;

        _applyResult(validatedResult, preserveExistingProfile: true);

        if (validatedResult.isSuccess && previousError != null) {
          _lastResult = previousError;
        }

        _notify();
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!_isCurrentSession(generation) ||
            observation != _observationGeneration) {
          return;
        }

        _applyResult(_failure('unknown'), preserveExistingProfile: true);

        _notify();
      },
    );
  }

  // ========================================
  // ERROR MANAGEMENT
  // ========================================

  void clearError() {
    if (_isDisposed || _lastResult == null) {
      return;
    }

    _lastResult = null;

    _notify();
  }

  // ========================================
  // RESOURCE DISPOSAL
  // ========================================

  @override
  void dispose() {
    _isDisposed = true;

    _sessionGeneration++;
    _observationGeneration++;

    final subscription = _profileSubscription;

    _profileSubscription = null;

    if (subscription != null) {
      unawaited(subscription.cancel());
    }

    super.dispose();
  }
}
