import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';
import 'package:project_sentry_mobile_app/providers/contact_controller.dart';
import 'package:project_sentry_mobile_app/providers/contact_scope.dart';
import 'package:project_sentry_mobile_app/screens/contacts/add_contact_screen.dart';

import 'contact_controller_test.dart' show FakeContacts;

void main() {
  const id = 'SNT-ABCD-EFGH-JKLM';
  late FakeContacts service;
  late ContactController controller;
  final contact = Contact(
    contactUid: 'target',
    sentryId: id,
    addedAt: DateTime.utc(2026),
  );
  DirectoryUser user({String uid = 'target', String sentryId = id}) =>
      DirectoryUser(
        uid: uid,
        sentryId: sentryId,
        displayName: 'Target',
        createdAt: DateTime.utc(2026),
      );
  Future<void> launch(WidgetTester tester) async {
    service = FakeContacts();
    controller = ContactController(service)..activate('owner');
    await tester.pumpWidget(
      ContactScope(
        controller: controller,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const AddContactScreen(uid: 'owner'),
                  ),
                ),
                child: const Text('Open contacts'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open contacts'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), id);
    await tester.tap(find.text('Search User'));
  }

  Future<void> resolve(WidgetTester tester, DirectoryUser value) async {
    service.lookup.complete(ContactResult.success(data: value));
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await service.events.close();
  }

  final add = find.widgetWithText(FilledButton, 'Add to Contacts');
  testWidgets('unknown user has no preview', (tester) async {
    await launch(tester);
    service.lookup.complete(
      const ContactResult.failure(
        code: 'user-not-found',
        description: 'Not found',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Not found'), findsOneWidget);
    expect(add, findsNothing);
    await finish(tester);
  });
  testWidgets('mismatched identity is rejected', (tester) async {
    await launch(tester);
    await resolve(tester, user(sentryId: 'SNT-ABCD-EFGH-JKLN'));
    expect(add, findsNothing);
    expect(
      find.text('The contact identity could not be verified.'),
      findsOneWidget,
    );
    await finish(tester);
  });
  testWidgets('self contact is disabled', (tester) async {
    await launch(tester);
    await resolve(tester, user(uid: 'owner'));
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    expect(service.adds, 0);
    await finish(tester);
  });
  testWidgets('observed duplicate is disabled', (tester) async {
    await launch(tester);
    await resolve(tester, user());
    service.events.add(ContactResult.success(data: [contact]));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    expect(service.adds, 0);
    await finish(tester);
  });
  testWidgets('addition locks and returns on success', (tester) async {
    await launch(tester);
    await resolve(tester, user());
    await tester.tap(add);
    await tester.pump();
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    expect(service.adds, 1);
    service.pending.complete(ContactResult.success(data: contact));
    await tester.pumpAndSettle();
    expect(find.text('Open contacts'), findsOneWidget);
    await finish(tester);
  });
  testWidgets('failed addition remains on screen', (tester) async {
    await launch(tester);
    await resolve(tester, user());
    await tester.tap(add);
    service.pending.complete(
      const ContactResult.failure(
        code: 'unavailable',
        description: 'Retry later',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry later'), findsOneWidget);
    expect(tester.widget<FilledButton>(add).onPressed, isNotNull);
    await finish(tester);
  });
  testWidgets('committed addition refreshes without replay', (tester) async {
    await launch(tester);
    await resolve(tester, user());
    await tester.tap(add);
    service.pending.complete(
      const ContactResult.failure(
        code: 'committed-refresh-required',
        description: 'Refresh required',
      ),
    );
    await tester.pumpAndSettle();
    expect(service.adds, 1);
    expect(service.watches, 2);
    expect(find.text('Open contacts'), findsOneWidget);
    await finish(tester);
  });
}
