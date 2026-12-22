import 'dart:async';

import '../core/utils/auth_session_guard.dart';
import '../core/utils/observation_revision.dart';
import '../core/utils/committed_read_recovery.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants/sentry_id_constants.dart';
import '../core/utils/profile_error_mapper.dart';
import '../core/utils/sentry_id_generator.dart';
import '../models/directory_user.dart';
import '../models/profile_result.dart';
import '../models/user_profile.dart';

abstract class UserProfileService {
  Future<ProfileResult> getProfile();

  Future<ProfileResult> createProfile({required String displayName});

  Future<ProfileResult> updateProfile({required String displayName});

  Stream<ProfileResult> watchProfile();
}

class FirebaseUserProfileService implements UserProfileService {
  FirebaseUserProfileService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    String Function()? idGenerator,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _idGenerator = idGenerator ?? SentryIdGenerator.generate;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final String Function() _idGenerator;

  static const String collectionName = 'users';
  static const String directoryCollectionName = 'userDirectory';
  static const int maxAllocationAttempts = 5;

  String? get _currentUid => _auth.currentUser?.uid;

  DocumentReference<Map<String, dynamic>> _profileReference(String uid) {
    return _firestore.collection(collectionName).doc(uid);
  }

  DocumentReference<Map<String, dynamic>> _directoryReference(String sentryId) {
    return _firestore.collection(directoryCollectionName).doc(sentryId);
  }

  ProfileResult _failure(String code) {
    return ProfileResult.failure(
      code: code,
      description: ProfileErrorMapper.getMessage(code),
    );
  }

  bool _isCurrentSession(String uid, [AuthSessionGuard? guard]) =>
      _currentUid == uid && (guard?.isCurrent ?? true);

  AuthSessionGuard _captureSession(String uid) => AuthSessionGuard(
    uid: uid,
    currentUid: () => _currentUid,
    changes: _auth.authStateChanges().map((user) => user?.uid),
  );

  void _requireSession(String uid, AuthSessionGuard guard) {
    if (!_isCurrentSession(uid, guard)) {
      throw const _ProfileOperationException('session-changed');
    }
  }

  ProfileResult _mapError(Object error, String uid, [AuthSessionGuard? guard]) {
    if (!_isCurrentSession(uid, guard)) {
      return _failure('session-changed');
    }

    if (error is CommittedReadUnavailable) {
      return _failure('committed-refresh-required');
    }
    if (error is CommittedReadSessionChanged) {
      return _failure('session-changed');
    }
    if (error is _ProfileOperationException) {
      return _failure(error.code);
    }

    if (error is FirebaseException) {
      return _failure(error.code);
    }

    return _failure('unknown');
  }

  UserProfile? _readProfile(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (!snapshot.exists) {
      return null;
    }

    final data = snapshot.data();

    if (data == null) {
      throw const _ProfileOperationException('invalid-profile-data');
    }

    try {
      return UserProfile.fromFirestore(uid: snapshot.id, data: data);
    } on FormatException {
      throw const _ProfileOperationException('invalid-profile-data');
    }
  }

  DirectoryUser _readDirectory(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();

    if (!snapshot.exists || data == null) {
      throw const _ProfileOperationException('identity-mismatch');
    }

    try {
      return DirectoryUser.fromFirestore(sentryId: snapshot.id, data: data);
    } on FormatException {
      throw const _ProfileOperationException('invalid-directory-data');
    }
  }

  void _verifyDirectory(UserProfile profile, DirectoryUser directory) {
    if (directory.uid != profile.uid ||
        directory.sentryId != profile.sentryId ||
        directory.displayName != profile.displayName) {
      throw const _ProfileOperationException('identity-mismatch');
    }
  }

  String _generateCandidate() {
    final candidate = _idGenerator();

    if (!SentryIdConstants.isValid(candidate)) {
      throw const _ProfileOperationException('identity-allocation-failed');
    }

    return candidate;
  }

  Future<UserProfile?> _fetchProfile(String uid, AuthSessionGuard guard) async {
    _requireSession(uid, guard);

    final snapshot = await _profileReference(uid)
        .get(const GetOptions(source: Source.server));

    _requireSession(uid, guard);

    if (snapshot.metadata.hasPendingWrites || snapshot.metadata.isFromCache) {
      throw const _ProfileOperationException('unavailable');
    }

    return _readProfile(snapshot);
  }

  Future<ProfileResult> _fetchResult(String uid, AuthSessionGuard guard) async {
    final result = await _firestore.runTransaction<ProfileResult>((
      transaction,
    ) async {
      _requireSession(uid, guard);
      final profile = _readProfile(
        await transaction.get(_profileReference(uid)),
      );
      _requireSession(uid, guard);
      if (profile == null) return const ProfileResult.success();
      final id = profile.sentryId;
      if (id == null) {
        throw const _ProfileOperationException('identity-allocation-failed');
      }
      final directory = _readDirectory(
        await transaction.get(_directoryReference(id)),
      );
      _requireSession(uid, guard);
      _verifyDirectory(profile, directory);
      return ProfileResult.success(profile: profile);
    });
    _requireSession(uid, guard);
    return result;
  }

  Future<ProfileResult> _recoverProfile(String uid, AuthSessionGuard guard) {
    return recoverCommittedRead(
      read: () async {
        final result = await _fetchResult(uid, guard);
        if (result.profile == null) {
          throw const _ProfileOperationException('identity-mismatch');
        }
        return result;
      },
      isCurrent: () => _isCurrentSession(uid, guard),
      isTransient: (error) =>
          error is FirebaseException && isTransientReadCode(error.code),
    );
  }

  // ==========================================
  // PROFILE RETRIEVAL AND AUTOMATIC MIGRATION
  // ==========================================

  @override
  Future<ProfileResult> getProfile() async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    final guard = _captureSession(uid);
    try {
      _requireSession(uid, guard);
      final profile = await _fetchProfile(uid, guard);

      if (profile == null) {
        return const ProfileResult.success();
      }

      if (profile.requiresSentryIdMigration) {
        await _migrateProfile(uid, guard);
        return await _recoverProfile(uid, guard);
      }

      return await _fetchResult(uid, guard);
    } catch (error) {
      return _mapError(error, uid, guard);
    } finally {
      await guard.close();
    }
  }

  Future<void> _migrateProfile(String uid, AuthSessionGuard guard) async {
    for (var attempt = 0; attempt < maxAllocationAttempts; attempt++) {
      _requireSession(uid, guard);

      final candidate = _generateCandidate();

      final migrated = await _firestore.runTransaction<bool>((
        transaction,
      ) async {
        _requireSession(uid, guard);

        final profileRef = _profileReference(uid);
        final profile = _readProfile(await transaction.get(profileRef));

        _requireSession(uid, guard);

        if (profile == null) {
          throw const _ProfileOperationException('not-found');
        }

        if (profile.hasSentryId) {
          return true;
        }

        final directoryRef = _directoryReference(candidate);
        final existing = await transaction.get(directoryRef);

        _requireSession(uid, guard);

        if (existing.exists) {
          return false;
        }

        transaction.update(profileRef, {
          'sentryId': candidate,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        transaction.set(directoryRef, {
          'uid': uid,
          'displayName': profile.displayName,
          'createdAt': FieldValue.serverTimestamp(),
        });

        return true;
      });

      _requireSession(uid, guard);

      if (migrated) {
        return;
      }
    }

    throw const _ProfileOperationException('identity-allocation-failed');
  }

  // ==========================================
  // NEW PROFILE AND IDENTITY CREATION
  // ==========================================

  @override
  Future<ProfileResult> createProfile({required String displayName}) async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    final name = displayName.trim();

    if (!UserProfile.isValidDisplayName(name)) {
      return _failure('invalid-display-name');
    }

    final guard = _captureSession(uid);
    try {
      _requireSession(uid, guard);
      for (var attempt = 0; attempt < maxAllocationAttempts; attempt++) {
        _requireSession(uid, guard);

        final candidate = _generateCandidate();

        final created = await _firestore.runTransaction<bool>((
          transaction,
        ) async {
          _requireSession(uid, guard);

          final profileRef = _profileReference(uid);
          final existingProfile = await transaction.get(profileRef);

          _requireSession(uid, guard);

          if (existingProfile.exists) {
            throw const _ProfileOperationException('already-exists');
          }

          final directoryRef = _directoryReference(candidate);
          final existingDirectory = await transaction.get(directoryRef);

          _requireSession(uid, guard);

          if (existingDirectory.exists) {
            return false;
          }

          transaction.set(profileRef, {
            'displayName': name,
            'sentryId': candidate,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

          transaction.set(directoryRef, {
            'uid': uid,
            'displayName': name,
            'createdAt': FieldValue.serverTimestamp(),
          });

          return true;
        });

        _requireSession(uid, guard);

        if (created) {
          return await _recoverProfile(uid, guard);
        }
      }

      return _failure('identity-allocation-failed');
    } catch (error) {
      return _mapError(error, uid, guard);
    } finally {
      await guard.close();
    }
  }

  // ==========================================
  // ATOMIC PROFILE AND DIRECTORY UPDATE
  // ==========================================

  @override
  Future<ProfileResult> updateProfile({required String displayName}) async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure('unauthenticated');
    }

    final name = displayName.trim();

    if (!UserProfile.isValidDisplayName(name)) {
      return _failure('invalid-display-name');
    }

    final guard = _captureSession(uid);
    try {
      _requireSession(uid, guard);
      final existing = await _fetchProfile(uid, guard);

      if (existing == null) {
        return _failure('not-found');
      }

      if (existing.requiresSentryIdMigration) {
        await _migrateProfile(uid, guard);
      }

      await _firestore.runTransaction<void>((transaction) async {
        _requireSession(uid, guard);

        final profileRef = _profileReference(uid);
        final profile = _readProfile(await transaction.get(profileRef));

        _requireSession(uid, guard);

        if (profile == null) {
          throw const _ProfileOperationException('not-found');
        }

        final sentryId = profile.sentryId;

        if (sentryId == null) {
          throw const _ProfileOperationException('identity-mismatch');
        }

        final directoryRef = _directoryReference(sentryId);

        final directory = _readDirectory(await transaction.get(directoryRef));

        _requireSession(uid, guard);
        _verifyDirectory(profile, directory);

        transaction.update(profileRef, {
          'displayName': name,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        transaction.update(directoryRef, {'displayName': name});
      });

      _requireSession(uid, guard);

      return await _recoverProfile(uid, guard);
    } catch (error) {
      return _mapError(error, uid, guard);
    } finally {
      await guard.close();
    }
  }

  // ==========================================
  // REAL-TIME PROFILE OBSERVATION
  // ==========================================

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

      var stopped = false;
      final guard = _captureSession(uid);
      final revision = ObservationRevision();
      StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      profileSubscription;
      StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      directorySubscription;
      StreamSubscription<User?>? authSubscription;
      String? observedId;

      Future<void> stop() async {
        if (stopped) {
          return;
        }
        stopped = true;
        revision.close();
        await Future.wait<void>([
          if (profileSubscription != null) profileSubscription.cancel(),
          if (directorySubscription != null) directorySubscription!.cancel(),
          if (authSubscription != null) authSubscription.cancel(),
          guard.close(),
        ]);
      }

      void sessionChanged() {
        if (stopped) {
          return;
        }
        controller.add(_failure('session-changed'));
        unawaited(stop());
        controller.close();
      }

      void failed(Object error) {
        if (stopped) {
          return;
        }
        revision.advance();
        if (!_isCurrentSession(uid, guard)) {
          sessionChanged();
          return;
        }
        controller.add(_mapError(error, uid, guard));
      }

      Future<void> verify() async {
        if (stopped) {
          return;
        }
        if (!_isCurrentSession(uid, guard)) {
          sessionChanged();
          return;
        }
        final ticket = revision.advance();
        try {
          final result = await _fetchResult(uid, guard);
          if (!revision.accepts(ticket)) {
            return;
          }
          if (!_isCurrentSession(uid, guard)) {
            sessionChanged();
            return;
          }
          controller.add(result);
        } catch (error) {
          if (revision.accepts(ticket)) {
            failed(error);
          }
        }
      }

      void observeDirectory(String? id) {
        if (observedId == id) {
          return;
        }
        observedId = id;
        unawaited(directorySubscription?.cancel());
        directorySubscription = null;
        if (id == null) {
          return;
        }
        directorySubscription = _directoryReference(id)
            .snapshots(includeMetadataChanges: true)
            .listen(
              (snapshot) {
                if (stopped || observedId != id) {
                  return;
                }
                if (snapshot.metadata.hasPendingWrites ||
                    snapshot.metadata.isFromCache) {
                  return;
                }
                unawaited(verify());
              },
              onError: (Object error, StackTrace stack) {
                if (observedId == id) {
                  failed(error);
                }
              },
              onDone: () {
                if (!stopped && observedId == id) {
                  failed(const _ProfileOperationException('unavailable'));
                }
              },
            );
      }

      authSubscription = _auth.authStateChanges().listen(
        (user) {
          if (user?.uid != uid) {
            sessionChanged();
          }
        },
        onError: (Object error, StackTrace stackTrace) => sessionChanged(),
        onDone: sessionChanged,
      );

      profileSubscription = _profileReference(uid)
          .snapshots(includeMetadataChanges: true)
          .listen(
            (snapshot) {
              if (stopped) {
                return;
              }
              if (!_isCurrentSession(uid, guard)) {
                sessionChanged();
                return;
              }
              if (snapshot.metadata.hasPendingWrites ||
                  snapshot.metadata.isFromCache) {
                return;
              }
              try {
                final profile = _readProfile(snapshot);
                observeDirectory(profile?.sentryId);
                unawaited(verify());
              } catch (error) {
                observeDirectory(null);
                failed(error);
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              failed(error);
            },
            onDone: () {
              unawaited(stop());
              controller.close();
            },
          );

      controller.onCancel = stop;
    });
  }
}

class _ProfileOperationException implements Exception {
  const _ProfileOperationException(this.code);

  final String code;
}
