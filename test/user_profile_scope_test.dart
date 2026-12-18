import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/providers/user_profile_controller.dart';
import 'package:project_sentry_mobile_app/providers/user_profile_scope.dart';

import 'user_profile_service_test.dart' show FakeUserProfileService;

// ==========================================
// TEST WIDGET
// ==========================================

class ProfileStatusWidget extends StatelessWidget {
  const ProfileStatusWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = UserProfileScope.of(context);

    return Text(controller.profile?.displayName ?? controller.status.name);
  }
}

// ==========================================
// SCOPE TESTS
// ==========================================

void main() {
  late FakeUserProfileService service;

  late UserProfileController controller;

  setUp(() {
    service = FakeUserProfileService();

    controller = UserProfileController(service: service);
  });

  tearDown(() async {
    await controller.clearSession();

    controller.dispose();

    await service.dispose();
  });

  group('UserProfileScope', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Provides controller to descendant widgets', (tester) async {
      UserProfileController? retrieved;

      await tester.pumpWidget(
        UserProfileScope(
          controller: controller,
          child: Builder(
            builder: (context) {
              retrieved = UserProfileScope.of(context);

              return const SizedBox();
            },
          ),
        ),
      );

      expect(retrieved, same(controller));
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('maybeOf returns null without scope', (tester) async {
      UserProfileController? retrieved;

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            retrieved = UserProfileScope.maybeOf(context);

            return const SizedBox();
          },
        ),
      );

      expect(retrieved, isNull);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('of throws when scope is missing', (tester) async {
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            expect(
              () => UserProfileScope.of(context),
              throwsA(isA<FlutterError>()),
            );

            return const SizedBox();
          },
        ),
      );
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('read retrieves controller without dependency', (tester) async {
      UserProfileController? retrieved;

      await tester.pumpWidget(
        UserProfileScope(
          controller: controller,
          child: Builder(
            builder: (context) {
              retrieved = UserProfileScope.read(context);

              return const SizedBox();
            },
          ),
        ),
      );

      expect(retrieved, same(controller));
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('Reactive widgets rebuild after state changes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: UserProfileScope(
            controller: controller,
            child: const Scaffold(body: ProfileStatusWidget()),
          ),
        ),
      );

      expect(find.text('inactive'), findsOneWidget);

      await tester.runAsync(() async {
        await controller.activateSession('test_user_001');
      });

      await tester.pumpAndSettle();

      expect(find.text('missing'), findsOneWidget);

      await tester.runAsync(() async {
        await controller.createProfile(displayName: 'Sentry User');
      });

      await tester.pumpAndSettle();

      expect(find.text('Sentry User'), findsOneWidget);

      await tester.runAsync(() async {
        await controller.clearSession();
      });

      await tester.pumpAndSettle();

      expect(find.text('inactive'), findsOneWidget);

      expect(find.text('Sentry User'), findsNothing);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('Non-reactive widgets do not rebuild on notifications', (
      tester,
    ) async {
      int buildCount = 0;

      await tester.pumpWidget(
        UserProfileScope(
          controller: controller,
          child: Builder(
            builder: (context) {
              UserProfileScope.read(context);

              buildCount++;

              return const SizedBox();
            },
          ),
        ),
      );

      expect(buildCount, 1);

      await tester.runAsync(() async {
        await controller.activateSession('test_user_001');
      });

      await tester.pumpAndSettle();

      expect(buildCount, 1);

      await tester.runAsync(() async {
        await controller.clearSession();
      });
    });
  });
}
