import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/models/directory_user.dart';
import 'package:project_sentry_mobile_app/providers/contact_controller.dart';
import 'package:project_sentry_mobile_app/providers/contact_scope.dart';
import 'package:project_sentry_mobile_app/screens/contacts/add_contact_screen.dart';

import 'contact_controller_test.dart' show FakeContacts;

class _LookupService extends FakeContacts {
  final queries = <String>[];
  @override
  Future<ContactResult<DirectoryUser>> discoverUser({
    required String sentryId,
  }) {
    queries.add(sentryId);
    return super.discoverUser(sentryId: sentryId);
  }
}

void main() {
  const id = 'SNT-ABCD-EFGH-JKLM';
  late _LookupService service;
  late ContactController controller;

  Future<void> launch(WidgetTester tester) async {
    service = _LookupService();
    controller = ContactController(service)..activate('owner');
    await tester.pumpWidget(
      ContactScope(
        controller: controller,
        child: const MaterialApp(home: AddContactScreen(uid: 'owner')),
      ),
    );
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await service.events.close();
  }

  for (final input in ['', 'invalid', 'SNT-ABCD-EFGH-JKLI']) {
    testWidgets('invalid input rejected locally: $input', (tester) async {
      await launch(tester);
      await tester.enterText(find.byType(TextField), input);
      await tester.tap(find.text('Search User'));
      await tester.pump();
      expect(service.queries, isEmpty);
      expect(find.text('Please enter a valid SENTRY ID.'), findsOneWidget);
      await finish(tester);
    });
  }

  testWidgets('search normalizes input and locks pending request', (
    tester,
  ) async {
    await launch(tester);
    await tester.enterText(find.byType(TextField), '  ${id.toLowerCase()}  ');
    await tester.tap(find.text('Search User'));
    await tester.pump();
    expect(service.queries, [id]);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Search User'),
          )
          .onPressed,
      isNull,
    );
    service.lookup.complete(
      const ContactResult.failure(
        code: 'user-not-found',
        description: 'Not found',
      ),
    );
    await tester.pump();
    await finish(tester);
  });

  testWidgets('keyboard search uses same normalization', (tester) async {
    await launch(tester);
    await tester.enterText(find.byType(TextField), id.toLowerCase());
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(service.queries, [id]);
    service.lookup.complete(
      const ContactResult.failure(
        code: 'user-not-found',
        description: 'Not found',
      ),
    );
    await tester.pump();
    await finish(tester);
  });

  testWidgets('editing input clears previous identity', (tester) async {
    await launch(tester);
    await tester.enterText(find.byType(TextField), id);
    await tester.tap(find.text('Search User'));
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
    expect(find.text('Target'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'other');
    await tester.pump();
    expect(find.text('Target'), findsNothing);
    await finish(tester);
  });
}
