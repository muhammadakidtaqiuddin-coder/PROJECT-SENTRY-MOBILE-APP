import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';
import 'package:project_sentry_mobile_app/providers/auth_controller.dart';
import 'package:project_sentry_mobile_app/providers/auth_scope.dart';

import 'auth_controller_test.dart' show FakeAuthService;

// ==========================================
// FICTIONAL AUTHENTICATED USER
// ==========================================

const scopeTestUser = AuthUser(
  uid: 'scope_test_user_001',
  email: 'scope@example.com',
  displayName: 'Scope Test User',
);

// ==========================================
// AUTHENTICATION SCOPE TESTS
// ==========================================

void main() {
  late FakeAuthService service;

  late AuthController controller;

  setUp(() {
    service = FakeAuthService();

    controller = AuthController(service: service);
  });

  tearDown(() async {
    controller.dispose();

    await service.dispose();
  });

  group('Authentication scope', () {
    // ======================================
    // TEST 01
    // ======================================

    testWidgets('Provides authentication controller '
        'to descendant widgets', (tester) async {
      AuthController? retrievedController;

      await tester.pumpWidget(
        MaterialApp(
          home: AuthScope(
            controller: controller,

            child: Builder(
              builder: (context) {
                retrievedController = AuthScope.of(context);

                return const Scaffold(body: Text('Scope available'));
              },
            ),
          ),
        ),
      );

      expect(retrievedController, same(controller));

      expect(find.text('Scope available'), findsOneWidget);
    });

    // ======================================
    // TEST 02
    // ======================================

    testWidgets('maybeOf returns null when scope '
        'is unavailable', (tester) async {
      bool checked = false;

      AuthController? retrievedController;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              retrievedController = AuthScope.maybeOf(context);

              checked = true;

              return const Scaffold(body: Text('No scope'));
            },
          ),
        ),
      );

      expect(checked, isTrue);

      expect(retrievedController, isNull);
    });

    // ======================================
    // TEST 03
    // ======================================

    testWidgets('of throws FlutterError when scope '
        'is unavailable', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              expect(() => AuthScope.of(context), throwsA(isA<FlutterError>()));

              return const Scaffold(body: Text('Missing scope handled'));
            },
          ),
        ),
      );

      expect(find.text('Missing scope handled'), findsOneWidget);
    });

    // ======================================
    // TEST 04
    // ======================================

    testWidgets('Listening widgets update when '
        'authentication state changes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AuthScope(
            controller: controller,

            child: Builder(
              builder: (context) {
                final auth = AuthScope.of(context);

                return Scaffold(body: Text(auth.sessionStatus.name));
              },
            ),
          ),
        ),
      );

      expect(find.text('initialising'), findsOneWidget);

      service.emitUser(null);

      await tester.pump();
      await tester.pump();

      expect(find.text('unauthenticated'), findsOneWidget);

      service.emitUser(scopeTestUser);

      await tester.pump();
      await tester.pump();

      expect(find.text('authenticated'), findsOneWidget);

      service.emitUser(null);

      await tester.pump();
      await tester.pump();

      expect(find.text('unauthenticated'), findsOneWidget);
    });

    // ======================================
    // TEST 05
    // ======================================

    testWidgets('read retrieves controller without '
        'subscribing to state changes', (tester) async {
      int buildCount = 0;

      AuthController? retrievedController;

      await tester.pumpWidget(
        MaterialApp(
          home: AuthScope(
            controller: controller,

            child: Builder(
              builder: (context) {
                buildCount++;

                retrievedController = AuthScope.read(context);

                return const Scaffold(body: Text('Non-listening widget'));
              },
            ),
          ),
        ),
      );

      expect(retrievedController, same(controller));

      final initialBuildCount = buildCount;

      service.emitUser(scopeTestUser);

      await tester.pump();
      await tester.pump();

      expect(controller.isAuthenticated, isTrue);

      expect(buildCount, initialBuildCount);
    });

    // ======================================
    // TEST 06
    // ======================================

    testWidgets('read throws FlutterError when '
        'scope is unavailable', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              expect(
                () => AuthScope.read(context),
                throwsA(isA<FlutterError>()),
              );

              return const Scaffold(body: Text('Read error handled'));
            },
          ),
        ),
      );

      expect(find.text('Read error handled'), findsOneWidget);
    });
  });
}
