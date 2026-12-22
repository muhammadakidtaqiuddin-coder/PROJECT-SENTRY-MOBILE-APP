import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';
import 'package:project_sentry_mobile_app/providers/contact_controller.dart';
import 'package:project_sentry_mobile_app/providers/contact_scope.dart';

import 'contact_controller_test.dart' show FakeContacts;

void main() {
  late FakeContacts service;
  late FakeContacts otherService;
  late ContactController controller;
  late ContactController other;

  setUp(() {
    service = FakeContacts();
    otherService = FakeContacts();
    controller = ContactController(service);
    other = ContactController(otherService);
  });

  tearDown(() async {
    controller.dispose();
    other.dispose();
    await service.events.close();
    await otherService.events.close();
  });

  Widget probe(void Function(BuildContext) inspect) => Builder(
    builder: (context) {
      inspect(context);
      return const SizedBox.shrink();
    },
  );

  Widget scope(Widget child) =>
      ContactScope(controller: controller, child: child);

  testWidgets('of returns the supplied controller', (tester) async {
    await tester.pumpWidget(
      scope(
        probe((context) {
          expect(ContactScope.of(context), same(controller));
        }),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('maybeOf returns null outside scope and controller inside', (
    tester,
  ) async {
    await tester.pumpWidget(
      probe((context) {
        expect(ContactScope.maybeOf(context), isNull);
      }),
    );
    await tester.pumpWidget(
      scope(
        probe((context) {
          expect(ContactScope.maybeOf(context), same(controller));
        }),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('read returns the supplied controller', (tester) async {
    await tester.pumpWidget(
      scope(
        probe((context) {
          expect(ContactScope.read(context), same(controller));
        }),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('required access throws FlutterError outside scope', (
    tester,
  ) async {
    await tester.pumpWidget(
      probe((context) {
        expect(() => ContactScope.of(context), throwsA(isA<FlutterError>()));
        expect(() => ContactScope.read(context), throwsA(isA<FlutterError>()));
      }),
    );
  });

  testWidgets('reactive access rebuilds on controller notification', (
    tester,
  ) async {
    var builds = 0;
    bool? loading;
    await tester.pumpWidget(
      scope(
        probe((context) {
          builds++;
          loading = ContactScope.of(context).loading;
        }),
      ),
    );
    final initial = builds;
    controller.activate('owner');
    await tester.pump();
    expect(builds, greaterThan(initial));
    expect(loading, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('read does not subscribe the widget to notifications', (
    tester,
  ) async {
    var builds = 0;
    await tester.pumpWidget(
      scope(
        probe((context) {
          builds++;
          expect(ContactScope.read(context), same(controller));
        }),
      ),
    );
    final initial = builds;
    controller.activate('owner');
    await tester.pump();
    expect(builds, initial);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('replacement redirects dependency and detaches old notifier', (
    tester,
  ) async {
    ContactController? observed;
    var builds = 0;
    final child = probe((context) {
      builds++;
      observed = ContactScope.of(context);
    });
    await tester.pumpWidget(scope(child));
    await tester.pumpWidget(ContactScope(controller: other, child: child));
    expect(observed, same(other));
    final initial = builds;
    controller.activate('old');
    await tester.pump();
    expect(builds, initial);
    other.activate('new');
    await tester.pump();
    expect(builds, greaterThan(initial));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('nested scope resolves the nearest controller', (tester) async {
    await tester.pumpWidget(
      scope(
        Builder(
          builder: (context) {
            expect(ContactScope.of(context), same(controller));
            return ContactScope(
              controller: other,
              child: probe((inner) {
                expect(ContactScope.of(inner), same(other));
                expect(ContactScope.read(inner), same(other));
              }),
            );
          },
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('session and loading transitions propagate to dependent', (
    tester,
  ) async {
    String? uid;
    bool? loading;
    await tester.pumpWidget(
      scope(
        probe((context) {
          final state = ContactScope.of(context);
          uid = state.uid;
          loading = state.loading;
        }),
      ),
    );
    controller.activate('owner');
    await tester.pump();
    expect(uid, 'owner');
    expect(loading, isTrue);
    service.events.add(const ContactResult.success(data: []));
    await tester.pump();
    expect(loading, isFalse);
    controller.activate(null);
    await tester.pump();
    expect(uid, isNull);
    expect(loading, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('unmount detaches scope without disposing external controller', (
    tester,
  ) async {
    var builds = 0;
    await tester.pumpWidget(
      scope(
        probe((context) {
          builds++;
          ContactScope.of(context);
        }),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    final initial = builds;
    controller.activate('owner');
    await tester.pump();
    expect(controller.uid, 'owner');
    expect(builds, initial);
    expect(tester.takeException(), isNull);
  });
}
