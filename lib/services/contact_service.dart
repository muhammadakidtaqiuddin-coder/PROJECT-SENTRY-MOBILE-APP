import 'dart:async';

import '../core/utils/auth_session_guard.dart';
import '../core/utils/committed_read_recovery.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants/sentry_id_constants.dart';
import '../core/utils/contact_error_mapper.dart';
import '../models/user_profile.dart';
import '../models/contact.dart';
import '../models/contact_result.dart';
import '../models/directory_user.dart';

/// Defines the contact management operations supported
/// by PROJECT SENTRY.
///
/// Implementations must obtain the contact collection
/// owner's UID from the authenticated session.
///
/// Contact relationships are unidirectional.
abstract class ContactService {
  // ==========================================
  // USER DISCOVERY
  // ==========================================

  /// Discovers a user through an exact SENTRY ID lookup.
  ///
  /// Implementations must normalise user input before
  /// validating the identifier.
  ///
  /// A successful result must contain a DirectoryUser.
  Future<ContactResult<DirectoryUser>> discoverUser({required String sentryId});

  // ==========================================
  // CONTACT CREATION
  // ==========================================

  /// Adds a user to the authenticated account's
  /// personal contacts collection.
  ///
  /// Implementations must independently resolve and
  /// validate the supplied SENTRY identifier.
  ///
  /// Self-contact and duplicate contact creation
  /// must be rejected.
  ///
  /// A successful result must contain a Contact.
  Future<ContactResult<Contact>> addContact({required String sentryId});

  // ==========================================
  // CONTACT RETRIEVAL
  // ==========================================

  /// Retrieves the authenticated account's contacts.
  ///
  /// A successful result must contain a contact list.
  /// An empty list represents an account with no contacts.
  Future<ContactResult<List<Contact>>> getContacts();

  // ==========================================
  // CONTACT REMOVAL
  // ==========================================

  /// Removes a contact from the authenticated account's
  /// personal contacts collection.
  ///
  /// Removing a contact must not modify the other
  /// account's contacts or delete conversation history.
  Future<ContactResult<void>> removeContact({required String contactUid});

  // ==========================================
  // REAL-TIME CONTACT OBSERVATION
  // ==========================================

  /// Observes the authenticated account's contact list.
  ///
  /// Implementations must prevent data from a different
  /// authenticated account from being delivered through
  /// an existing subscription.
  ///
  /// Successful events must contain a contact list.
  Stream<ContactResult<List<Contact>>> watchContacts();
}

class FirebaseContactService implements ContactService {
  FirebaseContactService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const String usersCollection = 'users';
  static const String directoryCollection = 'userDirectory';
  static const String contactsCollection = 'contacts';

  String? get _currentUid => _auth.currentUser?.uid;

  bool _isCurrentSession(String uid, [AuthSessionGuard? guard]) =>
      _currentUid == uid && (guard?.isCurrent ?? true);

  AuthSessionGuard _captureSession(String uid) => AuthSessionGuard(
    uid: uid,
    currentUid: () => _currentUid,
    changes: _auth.authStateChanges().map((user) => user?.uid),
  );

  void _requireSession(String uid, AuthSessionGuard guard) {
    if (!_isCurrentSession(uid, guard)) {
      throw const _ContactOperationException('session-changed');
    }
  }

  ContactResult<T> _failure<T>(String code) {
    return ContactResult<T>.failure(
      code: code,
      description: ContactErrorMapper.getMessage(code),
    );
  }

  ContactResult<T> _mapError<T>(
    Object error,
    String uid, [
    AuthSessionGuard? guard,
  ]) {
    if (!_isCurrentSession(uid, guard)) {
      return _failure<T>('session-changed');
    }

    if (error is CommittedReadUnavailable) {
      return _failure<T>('committed-refresh-required');
    }
    if (error is CommittedReadSessionChanged) {
      return _failure<T>('session-changed');
    }
    if (error is _ContactOperationException) {
      return _failure<T>(error.code);
    }

    if (error is FirebaseException) {
      return _failure<T>(error.code);
    }

    return _failure<T>('unknown');
  }

  DocumentReference<Map<String, dynamic>> _profileReference(String uid) {
    return _firestore.collection(usersCollection).doc(uid);
  }

  DocumentReference<Map<String, dynamic>> _directoryReference(String sentryId) {
    return _firestore.collection(directoryCollection).doc(sentryId);
  }

  CollectionReference<Map<String, dynamic>> _contactsReference(String uid) {
    return _profileReference(uid).collection(contactsCollection);
  }

  String _normaliseId(String input) {
    final sentryId = SentryIdConstants.normalize(input);

    if (!SentryIdConstants.isValid(sentryId)) {
      throw const _ContactOperationException('invalid-sentry-id');
    }

    return sentryId;
  }

  bool _isValidContactUid(String uid) {
    return uid.isNotEmpty &&
        uid == uid.trim() &&
        uid != '.' &&
        uid != '..' &&
        !uid.contains('/') &&
        uid.length <= 128;
  }

  DirectoryUser _parseDirectory(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    if (!snapshot.exists) {
      throw const _ContactOperationException('user-not-found');
    }

    final data = snapshot.data();

    if (data == null) {
      throw const _ContactOperationException('invalid-directory-data');
    }

    try {
      final user = DirectoryUser.fromFirestore(
        sentryId: snapshot.id,
        data: data,
      );
      if (!_isValidContactUid(user.uid)) {
        throw const _ContactOperationException('invalid-directory-data');
      }
      return user;
    } on FormatException {
      throw const _ContactOperationException('invalid-directory-data');
    }
  }

  Contact _parseContact(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (!snapshot.exists) {
      throw const _ContactOperationException('not-found');
    }

    final data = snapshot.data();

    if (data == null) {
      throw const _ContactOperationException('invalid-contact-data');
    }

    try {
      return Contact.fromFirestore(contactUid: snapshot.id, data: data);
    } on FormatException {
      throw const _ContactOperationException('invalid-contact-data');
    }
  }

  List<Contact> _parseContacts(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final contacts = snapshot.docs.map(_parseContact).toList();

    contacts.sort((first, second) {
      final dateComparison = second.addedAt.compareTo(first.addedAt);

      if (dateComparison != 0) {
        return dateComparison;
      }

      return first.contactUid.compareTo(second.contactUid);
    });

    return List<Contact>.unmodifiable(contacts);
  }

  void _verifyRegisteredProfile(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();

    if (!snapshot.exists || data == null) {
      throw const _ContactOperationException('identity-not-registered');
    }

    try {
      final profile = UserProfile.fromFirestore(uid: snapshot.id, data: data);

      if (!profile.hasSentryId) {
        throw const _ContactOperationException('identity-not-registered');
      }
    } on FormatException {
      throw const _ContactOperationException('identity-not-registered');
    }
  }

  // ==========================================
  // EXACT USER DISCOVERY
  // ==========================================

  @override
  Future<ContactResult<DirectoryUser>> discoverUser({
    required String sentryId,
  }) async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure<DirectoryUser>('unauthenticated');
    }

    final guard = _captureSession(uid);
    try {
      _requireSession(uid, guard);
      final identifier = _normaliseId(sentryId);

      final snapshot = await _directoryReference(identifier)
          .get(const GetOptions(source: Source.server));

      _requireSession(uid, guard);

      if (snapshot.metadata.hasPendingWrites || snapshot.metadata.isFromCache) {
        return _failure<DirectoryUser>('unavailable');
      }

      return ContactResult<DirectoryUser>.success(
        data: _parseDirectory(snapshot),
      );
    } catch (error) {
      return _mapError<DirectoryUser>(error, uid, guard);
    } finally {
      await guard.close();
    }
  }

  // ==========================================
  // TRANSACTIONAL CONTACT CREATION
  // ==========================================

  @override
  Future<ContactResult<Contact>> addContact({required String sentryId}) async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure<Contact>('unauthenticated');
    }

    final guard = _captureSession(uid);
    try {
      _requireSession(uid, guard);
      final identifier = _normaliseId(sentryId);

      final contactUid = await _firestore.runTransaction<String>((
        transaction,
      ) async {
        _requireSession(uid, guard);

        final ownerSnapshot = await transaction.get(_profileReference(uid));

        _requireSession(uid, guard);
        _verifyRegisteredProfile(ownerSnapshot);

        final directorySnapshot = await transaction.get(
          _directoryReference(identifier),
        );

        _requireSession(uid, guard);

        final directory = _parseDirectory(directorySnapshot);

        if (!_isValidContactUid(directory.uid)) {
          throw const _ContactOperationException('invalid-contact-uid');
        }

        if (directory.uid == uid) {
          throw const _ContactOperationException('self-contact');
        }

        final contactRef = _contactsReference(uid).doc(directory.uid);

        final existingContact = await transaction.get(contactRef);

        _requireSession(uid, guard);

        if (existingContact.exists) {
          throw const _ContactOperationException('already-exists');
        }

        transaction.set(contactRef, {
          'sentryId': identifier,
          'addedAt': FieldValue.serverTimestamp(),
        });

        return directory.uid;
      });

      _requireSession(uid, guard);

      return await recoverCommittedRead(
        read: () async {
          final snapshot = await _contactsReference(uid)
              .doc(contactUid)
              .get(const GetOptions(source: Source.server));
          _requireSession(uid, guard);
          if (snapshot.metadata.hasPendingWrites ||
              snapshot.metadata.isFromCache) {
            throw const _ContactOperationException('unavailable');
          }
          final contact = _parseContact(snapshot);
          if (contact.sentryId != identifier) {
            return _failure<Contact>('identity-mismatch');
          }
          return ContactResult<Contact>.success(data: contact);
        },
        isCurrent: () => _isCurrentSession(uid, guard),
        isTransient: (error) =>
            (error is FirebaseException && isTransientReadCode(error.code)) ||
            (error is _ContactOperationException &&
                isTransientReadCode(error.code)),
      );
    } catch (error) {
      return _mapError<Contact>(error, uid, guard);
    } finally {
      await guard.close();
    }
  }

  // ==========================================
  // CONTACT RETRIEVAL
  // ==========================================

  @override
  Future<ContactResult<List<Contact>>> getContacts() async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure<List<Contact>>('unauthenticated');
    }

    final guard = _captureSession(uid);
    try {
      _requireSession(uid, guard);
      final snapshot = await _contactsReference(uid)
          .get(const GetOptions(source: Source.server));

      _requireSession(uid, guard);

      if (snapshot.metadata.hasPendingWrites || snapshot.metadata.isFromCache) {
        return _failure<List<Contact>>('unavailable');
      }

      return ContactResult<List<Contact>>.success(
        data: _parseContacts(snapshot),
      );
    } catch (error) {
      return _mapError<List<Contact>>(error, uid, guard);
    } finally {
      await guard.close();
    }
  }

  // ==========================================
  // CONTACT REMOVAL
  // ==========================================

  @override
  Future<ContactResult<void>> removeContact({
    required String contactUid,
  }) async {
    final uid = _currentUid;

    if (uid == null) {
      return _failure<void>('unauthenticated');
    }

    if (!_isValidContactUid(contactUid)) {
      return _failure<void>('invalid-contact-uid');
    }

    final guard = _captureSession(uid);
    try {
      _requireSession(uid, guard);
      await _firestore.runTransaction<void>((transaction) async {
        _requireSession(uid, guard);

        final reference = _contactsReference(uid).doc(contactUid);

        final snapshot = await transaction.get(reference);

        _requireSession(uid, guard);

        if (!snapshot.exists) {
          throw const _ContactOperationException('not-found');
        }

        transaction.delete(reference);
      });

      _requireSession(uid, guard);

      return const ContactResult<void>.success();
    } catch (error) {
      return _mapError<void>(error, uid, guard);
    } finally {
      await guard.close();
    }
  }

  // ==========================================
  // REAL-TIME CONTACT OBSERVATION
  // ==========================================

  @override
  Stream<ContactResult<List<Contact>>> watchContacts() {
    final uid = _currentUid;

    if (uid == null) {
      return Stream.value(_failure<List<Contact>>('unauthenticated'));
    }

    return Stream<ContactResult<List<Contact>>>.multi((controller) {
      if (!_isCurrentSession(uid)) {
        controller.add(_failure<List<Contact>>('session-changed'));
        controller.close();
        return;
      }

      var stopped = false;

      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      contactSubscription;

      StreamSubscription<User?>? authSubscription;

      Future<void> stop() async {
        if (stopped) {
          return;
        }

        stopped = true;

        await contactSubscription?.cancel();
        await authSubscription?.cancel();
      }

      void sessionChanged() {
        if (stopped) {
          return;
        }

        controller.add(_failure<List<Contact>>('session-changed'));

        unawaited(stop());
        controller.close();
      }

      authSubscription = _auth.authStateChanges().listen(
        (user) {
          if (user?.uid != uid) {
            sessionChanged();
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          sessionChanged();
        },
      );

      contactSubscription = _contactsReference(uid)
          .snapshots(includeMetadataChanges: true)
          .listen(
            (snapshot) {
              if (stopped) {
                return;
              }

              if (!_isCurrentSession(uid)) {
                sessionChanged();
                return;
              }

              if (snapshot.metadata.hasPendingWrites ||
                  snapshot.metadata.isFromCache) {
                return;
              }

              try {
                controller.add(
                  ContactResult<List<Contact>>.success(
                    data: _parseContacts(snapshot),
                  ),
                );
              } catch (error) {
                controller.add(_mapError<List<Contact>>(error, uid));
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!stopped) {
                controller.add(_mapError<List<Contact>>(error, uid));
              }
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

class _ContactOperationException implements Exception {
  const _ContactOperationException(this.code);

  final String code;
}
