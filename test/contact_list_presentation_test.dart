import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';
import 'package:project_sentry_mobile_app/providers/contact_controller.dart';
import 'package:project_sentry_mobile_app/providers/contact_scope.dart';
import 'package:project_sentry_mobile_app/screens/contacts/contact_list_screen.dart';
import 'package:project_sentry_mobile_app/screens/contacts/add_contact_screen.dart';

import 'contact_controller_test.dart' show FakeContacts;

void main() {
  const id = 'SNT-ABCD-EFGH-JKLM';
  const secondId = 'SNT-2345-6789-NPQR';
  final first = Contact(
    contactUid: 'target',
    sentryId: id,
    addedAt: DateTime.utc(2026),
  );
  final second = Contact(
    contactUid: 'second',
    sentryId: secondId,
    addedAt: DateTime.utc(2026),
  );
  late FakeContacts service;
  late ContactController controller;
  Future<void> launch(WidgetTester tester) async {
    service = FakeContacts();
    controller = ContactController(service)..activate('owner');
    await tester.pumpWidget(
      ContactScope(
        controller: controller,
        child: const MaterialApp(home: ContactListScreen(uid: 'owner')),
      ),
    );
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await service.events.close();
  }

  void emit(List<Contact> contacts) =>
      service.events.add(ContactResult.success(data: contacts));
  void resolve() => service.lookup.complete(
    ContactResult.success(
      data: DirectoryUser(
        sentryId: id,
        uid: 'target',
        displayName: 'Target Name',
        createdAt: DateTime.utc(2026),
      ),
    ),
  );
  testWidgets('loading indicator displayed', (tester) async {
    await launch(tester);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('No contacts yet.'), findsNothing);
    await finish(tester);
  });
  testWidgets('empty contact list displayed', (tester) async {
    await launch(tester);
    emit([]);
    await tester.pump();
    expect(find.text('No contacts yet.'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await finish(tester);
  });
  testWidgets('multiple contacts rendered', (tester) async {
    await launch(tester);
    emit([first, second]);
    await tester.pump();
    expect(find.byKey(const ValueKey('target')), findsOneWidget);
    expect(find.byKey(const ValueKey('second')), findsOneWidget);
    await finish(tester);
  });
  testWidgets('resolved display name displayed', (tester) async {
    await launch(tester);
    emit([first]);
    resolve();
    await tester.pump();
    expect(find.text('Target Name'), findsOneWidget);
    expect(find.text(id), findsOneWidget);
    await finish(tester);
  });
  testWidgets('unresolved name falls back to identifier', (tester) async {
    await launch(tester);
    emit([first]);
    service.lookup.complete(
      const ContactResult.failure(
        code: 'user-not-found',
        description: 'Not found',
      ),
    );
    await tester.pump();
    expect(find.text(id), findsOneWidget);
    await finish(tester);
  });
  testWidgets('observation failure displays feedback', (tester) async {
    await launch(tester);
    service.events.addError(StateError('test failure'));
    await tester.pump();
    expect(find.text('Unable to load contacts. Please retry.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('No contacts yet.'), findsNothing);
    await finish(tester);
  });
  testWidgets('refresh restarts observation', (tester) async {
    await launch(tester);
    emit([]);
    await tester.pump();
    await tester.tap(find.byTooltip('Refresh contacts'));
    await tester.pump();
    expect(service.watches, 2);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    emit([]);
    await tester.pump();
    await finish(tester);
  });
  testWidgets('contact list updates reactively', (tester) async {
    await launch(tester);
    emit([]);
    await tester.pump();
    emit([first]);
    await tester.pump();
    expect(find.text(id), findsOneWidget);
    emit([]);
    await tester.pump();
    expect(find.text(id), findsNothing);
    expect(find.text('No contacts yet.'), findsOneWidget);
    await finish(tester);
  });
  testWidgets('resolved name updates reactively', (tester) async {
    await launch(tester);
    emit([first]);
    await tester.pump();
    expect(find.text('Target Name'), findsNothing);
    resolve();
    await tester.pump();
    expect(find.text('Target Name'), findsOneWidget);
    await finish(tester);
  });
  testWidgets('add contact navigation works', (tester) async {
    await launch(tester);
    emit([]);
    await tester.pump();
    await tester.tap(find.text('Add Contact'));
    await tester.pumpAndSettle();
    expect(find.byType(AddContactScreen), findsOneWidget);
    await finish(tester);
  });
}
