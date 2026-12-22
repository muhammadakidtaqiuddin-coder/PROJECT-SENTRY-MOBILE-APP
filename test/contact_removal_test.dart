import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/providers/contact_controller.dart';
import 'package:project_sentry_mobile_app/providers/contact_scope.dart';
import 'package:project_sentry_mobile_app/screens/contacts/contact_list_screen.dart';

import 'contact_controller_test.dart' show FakeContacts;

class RemovalService extends FakeContacts {
  final removed = <String>[];
  Completer<ContactResult<void>> removal = Completer<ContactResult<void>>();
  @override
  Future<ContactResult<void>> removeContact({required String contactUid}) {
    removed.add(contactUid);
    return removal.future;
  }
}

void main() {
  const id = 'SNT-ABCD-EFGH-JKLM';
  final first = Contact(
    contactUid: 'target',
    sentryId: id,
    addedAt: DateTime.utc(2026),
  );
  final second = Contact(
    contactUid: 'second',
    sentryId: 'SNT-2345-6789-NPQR',
    addedAt: DateTime.utc(2026),
  );
  late RemovalService service;
  late ContactController controller;
  void emit(List<Contact> entries) =>
      service.events.add(ContactResult.success(data: entries));
  Future<void> launch(WidgetTester tester) async {
    service = RemovalService();
    controller = ContactController(service)..activate('owner');
    await tester.pumpWidget(
      ContactScope(
        controller: controller,
        child: const MaterialApp(home: ContactListScreen(uid: 'owner')),
      ),
    );
    emit([first, second]);
    await tester.pump();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await service.events.close();
  }

  Future<void> dialog(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('target')),
        matching: find.byTooltip('Remove contact'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
  }

  testWidgets('confirmation identifies selected contact', (tester) async {
    await launch(tester);
    await dialog(tester);
    expect(find.textContaining(id), findsWidgets);
    expect(
      find.textContaining('This removes the contact from your list only.'),
      findsOneWidget,
    );
    expect(service.removed, isEmpty);
    await finish(tester);
  });
  testWidgets('cancel preserves contacts', (tester) async {
    await launch(tester);
    await dialog(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(service.removed, isEmpty);
    expect(controller.contacts, [first, second]);
    await finish(tester);
  });
  testWidgets('confirmation removes only selected UID', (tester) async {
    await launch(tester);
    await dialog(tester);
    await confirm(tester);
    expect(service.removed, ['target']);
    service.removal.complete(const ContactResult.success());
    emit([second]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('target')), findsNothing);
    expect(find.byKey(const ValueKey('second')), findsOneWidget);
    expect(find.text('Contact removed.'), findsOneWidget);
    await finish(tester);
  });
  //testWidgets('pending mutation disables removal and refresh', (tester) async {
  //  await launch(tester);
  //  await dialog(tester);
  //  await confirm(tester);
  //  for (final button in tester.widgetList<IconButton>(
  //    find.byTooltip('Remove contact'),
  //  )) {
  //    expect(button.onPressed, isNull);
  //  }
  //  expect(
  //    tester.widget<IconButton>(find.byTooltip('Refresh contacts')).onPressed,
  //    isNull,
  //  );
  //  service.removal.complete(const ContactResult.success());
  //  await tester.pumpAndSettle();
  //  await finish(tester);
  //});

  testWidgets('pending mutation disables removal and refresh', (tester) async {
    await launch(tester);
    await dialog(tester);
    await confirm(tester);

    final removeButtons = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Remove contact',
    );

    expect(removeButtons, findsNWidgets(2));

    for (final button in tester.widgetList<IconButton>(removeButtons)) {
      expect(button.onPressed, isNull);
    }

    final refreshButton = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Refresh contacts',
    );

    expect(refreshButton, findsOneWidget);

    expect(tester.widget<IconButton>(refreshButton).onPressed, isNull);

    service.removal.complete(const ContactResult.success());
    await tester.pumpAndSettle();
    await finish(tester);
  });

  testWidgets('failure preserves contact and permits retry', (tester) async {
    await launch(tester);
    await dialog(tester);
    await confirm(tester);
    service.removal.complete(
      const ContactResult.failure(
        code: 'unavailable',
        description: 'Please retry.',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Please retry.'), findsOneWidget);
    expect(controller.contacts, [first, second]);
    service.removal = Completer<ContactResult<void>>();
    await dialog(tester);
    await confirm(tester);
    expect(service.removed, ['target', 'target']);
    service.removal.complete(const ContactResult.success());
    await tester.pumpAndSettle();
    await finish(tester);
  });
  testWidgets('committed removal refreshes without replay', (tester) async {
    await launch(tester);
    await dialog(tester);
    await confirm(tester);
    service.removal.complete(
      const ContactResult.failure(
        code: 'committed-refresh-required',
        description: 'Refresh required',
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(service.watches, 2);
    expect(service.removed, ['target']);
    emit([second]);
    await tester.pumpAndSettle();
    expect(
      find.text('Contact removed. Refresh the list to confirm.'),
      findsOneWidget,
    );
    await finish(tester);
  });
  testWidgets('contact disappearing during confirmation prevents mutation', (
    tester,
  ) async {
    await launch(tester);
    await dialog(tester);
    emit([second]);
    await tester.pump();
    await confirm(tester);
    expect(service.removed, isEmpty);
    await finish(tester);
  });
  testWidgets('success waits for observed list update', (tester) async {
    await launch(tester);
    await dialog(tester);
    await confirm(tester);
    service.removal.complete(const ContactResult.success());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('target')), findsOneWidget);
    emit([second]);
    await tester.pump();
    expect(find.byKey(const ValueKey('target')), findsNothing);
    await finish(tester);
  });
}
