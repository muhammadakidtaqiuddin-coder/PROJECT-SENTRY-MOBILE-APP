import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_sentry_mobile_app/main.dart';
import 'package:project_sentry_mobile_app/models/auth_result.dart';
import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';
import 'package:project_sentry_mobile_app/providers/contact_controller.dart';
import 'package:project_sentry_mobile_app/providers/contact_scope.dart';

import 'auth_controller_test.dart' show FakeAuthService;
import 'contact_controller_test.dart' show FakeContacts;

void main() {
  const owner = AuthUser(uid: 'owner', email: 'owner@example.test');
  const other = AuthUser(uid: 'other', email: 'other@example.test');
  const id = 'SNT-ABCD-EFGH-JKLM';
  final contact = Contact(
    contactUid: 'target',
    sentryId: id,
    addedAt: DateTime.utc(2026),
  );
  late FakeAuthService auth;
  late FakeContacts service;
  //setUp(() {
  //auth = FakeAuthService();
  //service = FakeContacts();
  //});
  tearDown(() async {
    await auth.dispose();
    await service.events.close();
  });
  Future<ContactController> launch(WidgetTester tester) async {
    auth = FakeAuthService();
    service = FakeContacts();

    await tester.pumpWidget(MyApp(authService: auth, contactService: service));

    auth.emitUser(owner);

    await tester.pumpAndSettle();

    return tester.widget<ContactScope>(find.byType(ContactScope)).notifier!;
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('app activates contact session once', (tester) async {
    final controller = await launch(tester);
    expect(controller.uid, owner.uid);
    expect(service.watches, 1);
    auth.emitUser(owner);
    await tester.pumpAndSettle();
    expect(service.watches, 1);
    await finish(tester);
  });
  testWidgets('sign out clears contact state', (tester) async {
    final controller = await launch(tester);
    service.events.add(ContactResult.success(data: [contact]));
    expect(controller.contacts, [contact]);
    auth.emitUser(null);
    await tester.pumpAndSettle();
    expect(controller.uid, isNull);
    expect(controller.contacts, isEmpty);
    expect(controller.names, isEmpty);
    expect(service.events.hasListener, isFalse);
    await finish(tester);
  });
  testWidgets('account switch replaces observation', (tester) async {
    final controller = await launch(tester);
    auth.emitUser(other);
    await tester.pumpAndSettle();
    expect(controller.uid, other.uid);
    expect(service.watches, 2);
    expect(controller.contacts, isEmpty);
    await finish(tester);
  });
  testWidgets('add result and observed contact are reconciled', (tester) async {
    final controller = await launch(tester);

    final pending = controller.add(id);

    ContactResult<Contact>? result;
    pending.then((value) {
      result = value;
    });

    service.pending.complete(ContactResult.success(data: contact));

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

    service.events.add(ContactResult.success(data: [contact]));

    await tester.pump();
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result?.isSuccess, isTrue);
    expect(controller.contacts, [contact]);
    expect(controller.names['target'], 'Target');

    await finish(tester);
  });
  testWidgets('remove and empty observation clear list', (tester) async {
    final controller = await launch(tester);
    service.events.add(ContactResult.success(data: [contact]));
    final pending = controller.remove(contact.contactUid);
    service.events.add(const ContactResult.success(data: []));
    await tester.pump();
    expect((await pending).isSuccess, isTrue);
    expect(controller.contacts, isEmpty);
    await finish(tester);
  });
  testWidgets('directory name resolves for matching contact', (tester) async {
    final controller = await launch(tester);
    service.events.add(ContactResult.success(data: [contact]));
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
    await tester.pump();
    expect(controller.names['target'], 'Target');
    await finish(tester);
  });
  testWidgets('observation failure recovers after refresh', (tester) async {
    final controller = await launch(tester);
    service.events.addError(StateError('test failure'));
    expect(controller.error, isNotNull);
    controller.refresh();
    service.events.add(const ContactResult.success(data: []));
    await tester.pump();
    expect(controller.error, isNull);
    expect(controller.loading, isFalse);
    await finish(tester);
  });
  testWidgets('committed mutation requests new observation', (tester) async {
    final controller = await launch(tester);
    final pending = controller.add(id);
    service.pending.complete(
      const ContactResult.failure(
        code: 'committed-refresh-required',
        description: 'Refresh required',
      ),
    );
    await tester.pump();
    expect((await pending).errorCode, 'committed-refresh-required');
    expect(service.watches, 2);
    service.events.add(ContactResult.success(data: [contact]));
    await tester.pump();
    expect(controller.contacts, [contact]);
    await finish(tester);
  });
  testWidgets('pending mutation cannot publish after account switch', (
    tester,
  ) async {
    final controller = await launch(tester);
    final pending = controller.add(id);
    auth.emitUser(other);
    await tester.pumpAndSettle();
    service.pending.complete(ContactResult.success(data: contact));
    await tester.pump();
    expect((await pending).errorCode, 'session-changed');
    expect(controller.contacts, isEmpty);
    await finish(tester);
  });
  testWidgets('app unmount cancels contact observation', (tester) async {
    await launch(tester);
    expect(service.events.hasListener, isTrue);
    await finish(tester);
    expect(service.events.hasListener, isFalse);
    auth.emitUser(other);
    await tester.pump();
    expect(service.watches, 1);
    expect(tester.takeException(), isNull);
  });
}
