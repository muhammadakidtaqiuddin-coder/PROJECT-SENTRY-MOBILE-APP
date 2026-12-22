import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';
import 'package:project_sentry_mobile_app/providers/contact_controller.dart';
import 'package:project_sentry_mobile_app/services/contact_service.dart';

class FakeContacts implements ContactService {
  final events = StreamController<ContactResult<List<Contact>>>.broadcast(
    sync: true,
  );
  final pending = Completer<ContactResult<Contact>>();
  final lookup = Completer<ContactResult<DirectoryUser>>();
  int adds = 0;
  int watches = 0;
  @override
  Stream<ContactResult<List<Contact>>> watchContacts() {
    watches++;
    return events.stream;
  }

  @override
  Future<ContactResult<Contact>> addContact({required String sentryId}) {
    adds++;
    return pending.future;
  }

  @override
  Future<ContactResult<DirectoryUser>> discoverUser({
    required String sentryId,
  }) => lookup.future;
  @override
  Future<ContactResult<List<Contact>>> getContacts() async =>
      const ContactResult.success(data: []);
  @override
  Future<ContactResult<void>> removeContact({
    required String contactUid,
  }) async => const ContactResult.success();
}

void main() {
  late FakeContacts service;
  late ContactController controller;
  const id = 'SNT-ABCD-EFGH-JKLM';
  final contact = Contact(
    contactUid: 'target',
    sentryId: id,
    addedAt: DateTime.utc(2026),
  );
  setUp(() {
    service = FakeContacts();
    controller = ContactController(service);
  });
  tearDown(() async {
    controller.dispose();
    await service.events.close();
  });
  test('inactive controller rejects mutation', () async {
    expect((await controller.add(id)).errorCode, 'unauthenticated');
    expect(service.adds, 0);
  });
  test('activation subscribes once and enters loading state', () {
    controller.activate('owner');
    controller.activate('owner');
    expect(controller.loading, isTrue);
    expect(service.watches, 1);
  });
  test('confirmed empty event clears loading', () {
    controller.activate('owner');
    service.events.add(const ContactResult.success(data: []));
    expect(controller.loading, isFalse);
    expect(controller.contacts, isEmpty);
  });
  test('contact list is immutable and clears on sign out', () {
    controller.activate('owner');
    service.events.add(ContactResult.success(data: [contact]));
    expect(() => controller.contacts.clear(), throwsUnsupportedError);
    controller.activate(null);
    expect(controller.contacts, isEmpty);
    expect(controller.names, isEmpty);
  });
  test('duplicate mutation is rejected while first is pending', () async {
    controller.activate('owner');
    final first = controller.add(id);
    expect(controller.mutationInProgress, isTrue);
    expect(
      (await controller.remove('target')).errorCode,
      'operation-in-progress',
    );
    service.pending.complete(ContactResult.success(data: contact));
    expect((await first).isSuccess, isTrue);
    expect(controller.mutationInProgress, isFalse);
    expect(service.adds, 1);
  });
  test('account switch rejects pending mutation result', () async {
    controller.activate('owner');
    final first = controller.add(id);
    controller.activate('other');
    service.pending.complete(ContactResult.success(data: contact));
    expect((await first).errorCode, 'session-changed');
  });
  test('committed refresh required restarts observation', () async {
    controller.activate('owner');
    final first = controller.add(id);
    service.pending.complete(
      const ContactResult.failure(
        code: 'committed-refresh-required',
        description: 'Refresh required',
      ),
    );
    expect((await first).errorCode, 'committed-refresh-required');
    expect(service.watches, 2);
    expect(controller.mutationInProgress, isFalse);
  });
  test('stream error invalidates pending name lookup', () async {
    controller.activate('owner');
    service.events.add(ContactResult.success(data: [contact]));
    service.events.addError(StateError('test error'));
    service.lookup.complete(
      ContactResult.success(
        data: DirectoryUser(
          sentryId: id,
          uid: 'target',
          displayName: 'Target',
          createdAt: DateTime.utc(2026),
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.names, isEmpty);
    expect(controller.contacts, isEmpty);
    expect(controller.error, isNotNull);
  });
}
