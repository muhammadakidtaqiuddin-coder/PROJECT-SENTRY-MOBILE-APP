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

  void noFeedback() {
    expect(find.text('Contact removed.'), findsNothing);
    expect(
      find.text('Contact removed. Refresh the list to confirm.'),
      findsNothing,
    );
    expect(find.text('Your session changed.'), findsNothing);
  }

  for (final next in <String?>[null, 'other']) {
    testWidgets('confirmation invalidated by session $next', (tester) async {
      await launch(tester);
      await dialog(tester);
      controller.activate(next);
      await tester.pump();
      await confirm(tester);
      expect(service.removed, isEmpty);
      expect(find.text('Session unavailable'), findsOneWidget);
      noFeedback();
      await finish(tester);
    });
  }

  testWidgets('refresh invalidates confirmation', (tester) async {
    await launch(tester);
    await dialog(tester);
    controller.refresh();
    emit([first, second]);
    await tester.pump();
    await confirm(tester);
    expect(service.removed, isEmpty);
    expect(service.watches, 2);
    await dialog(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await finish(tester);
  });

  for (final next in <String?>[null, 'other']) {
    testWidgets('pending removal invalidated by session $next', (tester) async {
      await launch(tester);
      await dialog(tester);
      await confirm(tester);
      controller.activate(next);
      await tester.pump();
      service.removal.complete(const ContactResult.success());
      await tester.pumpAndSettle();
      expect(service.removed, ['target']);
      expect(find.text('Session unavailable'), findsOneWidget);
      noFeedback();
      await finish(tester);
    });
  }

  testWidgets('controller replacement rejects stale completion', (
    tester,
  ) async {
    await launch(tester);
    await dialog(tester);
    await confirm(tester);
    final replacementService = RemovalService();
    final replacement = ContactController(replacementService)
      ..activate('owner');
    await tester.pumpWidget(
      ContactScope(
        controller: replacement,
        child: const MaterialApp(home: ContactListScreen(uid: 'owner')),
      ),
    );
    replacementService.events.add(ContactResult.success(data: [first, second]));
    await tester.pump();
    await dialog(tester);
    await confirm(tester);
    service.removal.complete(const ContactResult.success());
    await tester.pumpAndSettle();
    noFeedback();
    final buttons = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == 'Remove contact',
    );
    expect(buttons, findsNWidgets(2));
    for (final button in tester.widgetList<IconButton>(buttons)) {
      expect(button.onPressed, isNull);
    }
    expect(replacementService.removed, ['target']);
    replacementService.removal.complete(const ContactResult.success());
    await tester.pumpAndSettle();
    await finish(tester);
    replacement.dispose();
    await replacementService.events.close();
  });

  testWidgets('disposal during confirmation is safe', (tester) async {
    await launch(tester);
    await dialog(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(service.removed, isEmpty);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('disposal during removal is safe', (tester) async {
    await launch(tester);
    await dialog(tester);
    await confirm(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    service.removal.complete(const ContactResult.success());
    await tester.pump();
    expect(service.removed, ['target']);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('retry restarts failed observation', (tester) async {
    await launch(tester);
    service.events.addError(StateError('internal detail'));
    await tester.pump();
    expect(find.text('Unable to load contacts. Please retry.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(service.watches, 2);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    emit([first, second]);
    await tester.pump();
    expect(find.text('Retry'), findsNothing);
    expect(find.byKey(const ValueKey('target')), findsOneWidget);
    await finish(tester);
  });

  testWidgets('repeated removal callbacks cannot duplicate mutation', (
    tester,
  ) async {
    await launch(tester);
    final buttons = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == 'Remove contact',
    );
    expect(buttons, findsNWidgets(2));
    final callbacks = tester
        .widgetList<IconButton>(buttons)
        .map((w) => w.onPressed!)
        .toList();
    callbacks.first();
    callbacks.last();
    await tester.pumpAndSettle();
    expect(find.text('Remove contact?'), findsOneWidget);
    await confirm(tester);
    callbacks.last();
    await tester.pump();
    expect(service.removed, ['target']);
    service.removal.complete(const ContactResult.success());
    await tester.pumpAndSettle();
    await finish(tester);
  });

  testWidgets('refresh invalidates pending removal without replay', (
    tester,
  ) async {
    await launch(tester);
    await dialog(tester);
    await confirm(tester);
    controller.refresh();
    emit([first, second]);
    service.removal.complete(
      const ContactResult.failure(
        code: 'committed-refresh-required',
        description: 'Refresh required',
      ),
    );
    await tester.pumpAndSettle();
    expect(service.watches, 2);
    expect(service.removed, ['target']);
    noFeedback();
    await finish(tester);
  });
}
