import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';
import 'package:project_sentry_mobile_app/services/contact_service.dart';

/// Minimal test double for validating the contact
/// service interface and typed result contracts.
///
/// This is not a simulation of Firestore security
/// rules or transactional behaviour.
class StubContactService implements ContactService {
  StubContactService({required this.directoryUser, required this.contact});

  final DirectoryUser directoryUser;
  final Contact contact;

  bool shouldFail = false;

  String? lastSentryId;
  String? lastContactUid;

  ContactResult<T> _failure<T>() {
    return const ContactResult.failure(
      code: 'unavailable',
      description: 'Service unavailable.',
    );
  }

  @override
  Future<ContactResult<DirectoryUser>> discoverUser({
    required String sentryId,
  }) async {
    lastSentryId = sentryId;

    if (shouldFail) {
      return _failure<DirectoryUser>();
    }

    return ContactResult.success(data: directoryUser);
  }

  @override
  Future<ContactResult<Contact>> addContact({required String sentryId}) async {
    lastSentryId = sentryId;

    if (shouldFail) {
      return _failure<Contact>();
    }

    return ContactResult.success(data: contact);
  }

  @override
  Future<ContactResult<List<Contact>>> getContacts() async {
    if (shouldFail) {
      return _failure<List<Contact>>();
    }

    return ContactResult.success(data: List<Contact>.unmodifiable([contact]));
  }

  @override
  Future<ContactResult<void>> removeContact({
    required String contactUid,
  }) async {
    lastContactUid = contactUid;

    if (shouldFail) {
      return _failure<void>();
    }

    return const ContactResult<void>.success();
  }

  @override
  Stream<ContactResult<List<Contact>>> watchContacts() {
    return Stream.fromFuture(getContacts());
  }
}

void main() {
  const sentryId = 'SNT-K7M9-X2P4-R8T6';
  const contactUid = 'test_user_002';

  final timestamp = DateTime.utc(2026, 12, 22);

  final directoryUser = DirectoryUser(
    sentryId: sentryId,
    uid: contactUid,
    displayName: 'Test Contact',
    createdAt: timestamp,
  );

  final contact = Contact(
    contactUid: contactUid,
    sentryId: sentryId,
    addedAt: timestamp,
  );

  late StubContactService stub;
  late ContactService service;

  setUp(() {
    stub = StubContactService(directoryUser: directoryUser, contact: contact);

    service = stub;
  });

  group('ContactService - Discovery contract', () {
    test('CSC-01: Returns typed directory result', () async {
      final ContactResult<DirectoryUser> result = await service.discoverUser(
        sentryId: sentryId,
      );

      expect(result.isSuccess, isTrue);
      expect(result.data, directoryUser);
    });

    test('CSC-02: Accepts SENTRY ID input', () async {
      await service.discoverUser(sentryId: sentryId);

      expect(stub.lastSentryId, sentryId);
    });

    test('CSC-03: Supports discovery failure', () async {
      stub.shouldFail = true;

      final result = await service.discoverUser(sentryId: sentryId);

      expect(result.isFailure, isTrue);
      expect(result.data, isNull);
    });
  });

  group('ContactService - Addition contract', () {
    test('CSC-04: Returns typed contact result', () async {
      final ContactResult<Contact> result = await service.addContact(
        sentryId: sentryId,
      );

      expect(result.isSuccess, isTrue);
      expect(result.data, contact);
    });

    test('CSC-05: Accepts SENTRY ID for addition', () async {
      await service.addContact(sentryId: sentryId);

      expect(stub.lastSentryId, sentryId);
    });

    test('CSC-06: Supports contact addition failure', () async {
      stub.shouldFail = true;

      final result = await service.addContact(sentryId: sentryId);

      expect(result.isFailure, isTrue);
      expect(result.data, isNull);
    });
  });

  group('ContactService - Retrieval contract', () {
    test('CSC-07: Returns typed contact list', () async {
      final ContactResult<List<Contact>> result = await service.getContacts();

      expect(result.isSuccess, isTrue);
      expect(result.data, [contact]);
    });

    test('CSC-08: Supports retrieval failure', () async {
      stub.shouldFail = true;

      final result = await service.getContacts();

      expect(result.isFailure, isTrue);
      expect(result.data, isNull);
    });
  });

  group('ContactService - Removal contract', () {
    test('CSC-09: Returns successful void result', () async {
      final ContactResult<void> result = await service.removeContact(
        contactUid: contactUid,
      );

      expect(result.isSuccess, isTrue);
      expect(result.hasData, isFalse);
    });

    test('CSC-10: Accepts contact UID for removal', () async {
      await service.removeContact(contactUid: contactUid);

      expect(stub.lastContactUid, contactUid);
    });

    test('CSC-11: Supports removal failure', () async {
      stub.shouldFail = true;

      final result = await service.removeContact(contactUid: contactUid);

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'unavailable');
    });
  });

  group('ContactService - Observation contract', () {
    test('CSC-12: Returns typed observation stream', () async {
      final Stream<ContactResult<List<Contact>>> stream = service
          .watchContacts();

      final result = await stream.first;

      expect(result.isSuccess, isTrue);
      expect(result.data, [contact]);
    });

    test('CSC-13: Supports observation failure', () async {
      stub.shouldFail = true;

      final result = await service.watchContacts().first;

      expect(result.isFailure, isTrue);
      expect(result.data, isNull);
    });
  });
}
