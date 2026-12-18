import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/profile_error_mapper.dart';
import '../models/profile_result.dart';
import '../models/user_profile.dart';

// ==========================================
// USER PROFILE SERVICE CONTRACT
// ==========================================

abstract class UserProfileService {
  Future<ProfileResult> getProfile();

  Future<ProfileResult> createProfile({required String displayName});

  Future<ProfileResult> updateProfile({required String displayName});

  Stream<ProfileResult> watchProfile();
}

// ==========================================
// FIREBASE IMPLEMENTATION
// ==========================================

class FirebaseUserProfileService implements UserProfileService {
  FirebaseUserProfileService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const String collectionName = 'users';

  // ========================================
  // INTERNAL HELPERS
  // ========================================

  String? get _currentUid => _auth.currentUser?.uid;

  DocumentReference<Map<String, dynamic>> _profileReference(String uid) {
    return _firestore.collection(collectionName).doc(uid);
  }

  ProfileResult _failure(String code) {
    return ProfileResult.failure(
      code: code,
      description: ProfileErrorMapper.getMessage(code),
    );
  }

  bool _isCurrentSession(String uid) {
    return _currentUid == uid;
  }

  ProfileResult _parseSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    if (!snapshot.exists) {
      return const ProfileResult.success();
    }

    final data = snapshot.data();

    if (data == null) {
      return _failure('invalid-profile-data');
    }

    try {
      final profile = UserProfile.fromFirestore(uid: snapshot.id, data: data);

      return ProfileResult.success(profile: profile);
    } on FormatException {
      return _failure('invalid-profile-data');
    }
  }

  // ========================================
  // PROFILE RETRIEVAL
  // ========================================

  @override
  Future<ProfileResult> getProfile() async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    return _getProfileForUid(uid);
  }

  Future<ProfileResult> _getProfileForUid(String uid) async {
    if (!_isCurrentSession(uid)) {
      return _failure('session-changed');
    }

    try {
      final snapshot = await _profileReference(uid)
          .get(const GetOptions(source: Source.server));

      if (!_isCurrentSession(uid)) {
        return _failure('session-changed');
      }

      return _parseSnapshot(snapshot);
    } on FirebaseException catch (error) {
      return _failure(error.code);
    } catch (_) {
      return _failure('unknown');
    }
  }

  // ========================================
  // PROFILE CREATION
  // ========================================

  @override
  Future<ProfileResult> createProfile({required String displayName}) async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    final normalisedName = displayName.trim();

    if (!UserProfile.isValidDisplayName(normalisedName)) {
      return _failure('invalid-display-name');
    }

    try {
      final reference = _profileReference(uid);

      final created = await _firestore.runTransaction<bool>((
        transaction,
      ) async {
        if (!_isCurrentSession(uid)) {
          throw const _ProfileSessionChangedException();
        }

        final existingProfile = await transaction.get(reference);

        if (!_isCurrentSession(uid)) {
          throw const _ProfileSessionChangedException();
        }

        if (existingProfile.exists) {
          return false;
        }

        transaction.set(reference, {
          'displayName': normalisedName,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return true;
      });

      if (!_isCurrentSession(uid)) {
        return _failure('session-changed');
      }

      if (!created) {
        return _failure('already-exists');
      }

      // Await the retrieval so asynchronous exceptions remain
      // within the surrounding try-catch block.
      return await _getProfileForUid(uid);
    } on _ProfileSessionChangedException {
      return _failure('session-changed');
    } on FirebaseException catch (error) {
      return _failure(error.code);
    } catch (_) {
      return _failure('unknown');
    }
  }

  // ========================================
  // PROFILE UPDATE
  // ========================================

  @override
  Future<ProfileResult> updateProfile({required String displayName}) async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    final normalisedName = displayName.trim();

    if (!UserProfile.isValidDisplayName(normalisedName)) {
      return _failure('invalid-display-name');
    }

    try {
      final reference = _profileReference(uid);

      final updated = await _firestore.runTransaction<bool>((
        transaction,
      ) async {
        if (!_isCurrentSession(uid)) {
          throw const _ProfileSessionChangedException();
        }

        final existingProfile = await transaction.get(reference);

        if (!_isCurrentSession(uid)) {
          throw const _ProfileSessionChangedException();
        }

        if (!existingProfile.exists) {
          return false;
        }

        transaction.update(reference, {
          'displayName': normalisedName,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return true;
      });

      if (!_isCurrentSession(uid)) {
        return _failure('session-changed');
      }

      if (!updated) {
        return _failure('not-found');
      }

      // Preserve asynchronous exception handling.
      return await _getProfileForUid(uid);
    } on _ProfileSessionChangedException {
      return _failure('session-changed');
    } on FirebaseException catch (error) {
      return _failure(error.code);
    } catch (_) {
      return _failure('unknown');
    }
  }

  // ========================================
  // REAL-TIME PROFILE OBSERVATION
  // ========================================

  @override
  Stream<ProfileResult> watchProfile() {
    final uid = _currentUid;

    if (uid == null) {
      return Stream.value(_failure('unauthenticated'));
    }

    return Stream<ProfileResult>.multi((controller) {
      if (!_isCurrentSession(uid)) {
        controller.add(_failure('session-changed'));

        controller.close();

        return;
      }

      final subscription = _profileReference(uid)
          .snapshots(includeMetadataChanges: true)
          .listen(
            (snapshot) {
              // Prevent profile data from a previous account
              // being delivered to the current session.
              if (!_isCurrentSession(uid)) {
                controller.add(_failure('session-changed'));

                return;
              }

              // Ignore unconfirmed local writes and unresolved
              // server-generated timestamps.
              if (snapshot.metadata.hasPendingWrites) {
                return;
              }

              // Do not treat cached or potentially stale data
              // as authoritative profile information.
              if (snapshot.metadata.isFromCache) {
                return;
              }

              controller.add(_parseSnapshot(snapshot));
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!_isCurrentSession(uid)) {
                controller.add(_failure('session-changed'));

                return;
              }

              if (error is FirebaseException) {
                controller.add(_failure(error.code));
              } else {
                controller.add(_failure('unknown'));
              }
            },
            onDone: () {
              controller.close();
            },
          );

      // Explicitly cancel the underlying Firestore
      // subscription when observation is cancelled.
      controller.onCancel = subscription.cancel;
    });
  }
}

// ==========================================
// INTERNAL SESSION EXCEPTION
// ==========================================

class _ProfileSessionChangedException implements Exception {
  const _ProfileSessionChangedException();
}
