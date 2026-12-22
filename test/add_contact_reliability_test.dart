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
  testWidgets('discovery exception permits retry', (tester) async {
    await launch(tester);
    service.lookup.completeError(StateError('internal detail'));
    await tester.pumpAndSettle();
    expect(find.text('Contact operation failed.'), findsOneWidget);
    expect(find.textContaining('internal detail'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Search User'),
          )
          .onPressed,
      isNotNull,
    );
    await finish(tester);
  });
  for (final next in <String?>[null, 'other']) {
    testWidgets('discovery invalidated by session $next', (tester) async {
      await launch(tester);
      controller.activate(next);
      await resolve(tester, user());
      expect(find.text('Session unavailable'), findsOneWidget);
      expect(find.text('Target'), findsNothing);
      controller.activate('owner');
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(add, findsNothing);
      await finish(tester);
    });
  }
  testWidgets('refresh invalidates pending discovery', (tester) async {
    await launch(tester);
    controller.refresh();
    await resolve(tester, user());
    expect(add, findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await finish(tester);
  });
  testWidgets('account switch invalidates pending addition', (tester) async {
    await launch(tester);
    await resolve(tester, user());
    await tester.tap(add);
    controller.activate('other');
    service.pending.complete(ContactResult.success(data: contact));
    await tester.pumpAndSettle();
    expect(find.text('Session unavailable'), findsOneWidget);
    expect(find.text('Open contacts'), findsNothing);
    expect(service.adds, 1);
    await finish(tester);
  });
  testWidgets('refresh invalidates pending addition without replay', (
    tester,
  ) async {
    await launch(tester);
    await resolve(tester, user());
    await tester.tap(add);
    controller.refresh();
    service.pending.complete(
      const ContactResult.failure(
        code: 'committed-refresh-required',
        description: 'Refresh required',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add Contact'), findsOneWidget);
    expect(add, findsNothing);
    expect(service.adds, 1);
    expect(service.watches, 2);
    await finish(tester);
  });
  testWidgets('disposal during discovery is safe', (tester) async {
    await launch(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await resolve(tester, user());
    expect(tester.takeException(), isNull);
    await finish(tester);
  });
  testWidgets('disposal during addition is safe', (tester) async {
    await launch(tester);
    await resolve(tester, user());
    await tester.tap(add);
    await tester.pumpWidget(const SizedBox.shrink());
    service.pending.complete(ContactResult.success(data: contact));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(service.adds, 1);
    await finish(tester);
  });
}
