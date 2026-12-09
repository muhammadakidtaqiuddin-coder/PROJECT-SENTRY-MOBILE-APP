import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/auth_result.dart';

import 'package:project_sentry_mobile_app/providers/auth_controller.dart';

import 'package:project_sentry_mobile_app/services/auth_service.dart';

// ==========================================
// FICTIONAL TEST ACCOUNT
// ==========================================

const testUser = AuthUser(
  uid: 'test_user_001',
  email: 'test@example.com',
  displayName: 'Test User',
);

// ==========================================
// FAKE AUTHENTICATION SERVICE
// ==========================================

class FakeAuthService implements AuthService {
  final StreamController<AuthUser?> _sessionController =
      StreamController<AuthUser?>.broadcast();

  AuthUser? _currentUser;

  bool failSignIn = false;

  bool throwOnSignIn = false;

  int signInCalls = 0;

  Completer<AuthResult>? pendingSignIn;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> get authStateChanges => _sessionController.stream;

  void emitUser(AuthUser? user) {
    _currentUser = user;

    _sessionController.add(user);
  }

  void emitError() {
    _sessionController.addError(
      StateError('Simulated session error'),
      StackTrace.current,
    );
  }

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
  }) async {
    final user = AuthUser(uid: 'registered_user_001', email: email);

    emitUser(user);

    return AuthResult.success(
      user: user,
      message: 'Account created successfully.',
    );
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;

    if (throwOnSignIn) {
      throw StateError('Unexpected service failure');
    }

    final pending = pendingSignIn;

    if (pending != null) {
      final result = await pending.future;

      if (result.isSuccess && result.user != null) {
        emitUser(result.user);
      }

      return result;
    }

    if (failSignIn) {
      return const AuthResult.failure(
        code: 'invalid-credential',
        description: 'Invalid email address or password.',
      );
    }

    emitUser(testUser);

    return const AuthResult.success(
      user: testUser,
      message: 'Signed in successfully.',
    );
  }

  @override
  Future<AuthResult> sendPasswordReset({required String email}) async {
    return const AuthResult.success(
      message:
          'If an account exists for this email, '
          'password reset instructions will be sent.',
    );
  }

  @override
  Future<AuthResult> signOut() async {
    emitUser(null);

    return const AuthResult.success(message: 'Signed out successfully.');
  }

  Future<void> dispose() {
    return _sessionController.close();
  }
}

// ==========================================
// TEST HELPER
// ==========================================

Future<void> flushSessionEvents() async {
  await Future<void>.delayed(Duration.zero);
}

// ==========================================
// AUTHENTICATION CONTROLLER TESTS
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

  group('Authentication controller', () {
    // TEST 01
    test('Starts in initialising state', () {
      expect(controller.sessionStatus, AuthSessionStatus.initialising);

      expect(controller.isInitialising, isTrue);

      expect(controller.isAuthenticated, isFalse);

      expect(controller.currentUser, isNull);
    });

    // TEST 02
    test('Handles unauthenticated session', () async {
      service.emitUser(null);

      await flushSessionEvents();

      expect(controller.sessionStatus, AuthSessionStatus.unauthenticated);

      expect(controller.isInitialising, isFalse);
    });

    // TEST 03
    test('Handles restored user session', () async {
      service.emitUser(testUser);

      await flushSessionEvents();

      expect(controller.sessionStatus, AuthSessionStatus.authenticated);

      expect(controller.isAuthenticated, isTrue);

      expect(controller.currentUser?.uid, 'test_user_001');
    });

    // TEST 04
    test('Registration establishes session', () async {
      final result = await controller.register(
        email: 'new@example.com',
        password: 'ExamplePassword123!',
      );

      await flushSessionEvents();

      expect(result.isSuccess, isTrue);

      expect(controller.isAuthenticated, isTrue);

      expect(controller.currentUser?.email, 'new@example.com');
    });

    // TEST 05
    test('Successful login establishes session', () async {
      final result = await controller.signIn(
        email: 'test@example.com',
        password: 'ExamplePassword123!',
      );

      await flushSessionEvents();

      expect(result.isSuccess, isTrue);

      expect(controller.currentUser?.uid, 'test_user_001');

      expect(controller.isAuthenticated, isTrue);

      expect(controller.isLoading, isFalse);
    });

    // TEST 06
    test('Failed login exposes safe error message', () async {
      service.emitUser(null);

      await flushSessionEvents();

      service.failSignIn = true;

      final result = await controller.signIn(
        email: 'test@example.com',
        password: 'incorrect-password',
      );

      expect(result.isFailure, isTrue);

      expect(controller.errorMessage, 'Invalid email address or password.');

      expect(controller.isAuthenticated, isFalse);

      expect(controller.isLoading, isFalse);
    });

    // TEST 07
    test('Loading state remains active during operation', () async {
      service.pendingSignIn = Completer<AuthResult>();

      final future = controller.signIn(
        email: 'test@example.com',
        password: 'ExamplePassword123!',
      );

      expect(controller.isLoading, isTrue);

      service.pendingSignIn!.complete(const AuthResult.success(user: testUser));

      await future;

      await flushSessionEvents();

      expect(controller.isLoading, isFalse);
    });

    // TEST 08
    test('Rejects concurrent operations', () async {
      service.pendingSignIn = Completer<AuthResult>();

      final firstOperation = controller.signIn(
        email: 'test@example.com',
        password: 'ExamplePassword123!',
      );

      final secondResult = await controller.signIn(
        email: 'test@example.com',
        password: 'ExamplePassword123!',
      );

      expect(secondResult.isFailure, isTrue);

      expect(secondResult.errorCode, 'operation-in-progress');

      expect(service.signInCalls, 1);

      service.pendingSignIn!.complete(const AuthResult.success(user: testUser));

      await firstOperation;

      await flushSessionEvents();
    });

    // TEST 09
    test('Password reset returns generic confirmation', () async {
      service.emitUser(null);

      await flushSessionEvents();

      final result = await controller.sendPasswordReset(
        email: 'test@example.com',
      );

      expect(result.isSuccess, isTrue);

      expect(result.message, contains('If an account exists'));

      expect(controller.isAuthenticated, isFalse);
    });

    // TEST 10
    test('Logout clears authenticated session', () async {
      service.emitUser(testUser);

      await flushSessionEvents();

      final result = await controller.signOut();

      await flushSessionEvents();

      expect(result.isSuccess, isTrue);

      expect(controller.currentUser, isNull);

      expect(controller.sessionStatus, AuthSessionStatus.unauthenticated);
    });

    // TEST 11
    test('Clears previous operation result', () async {
      service.failSignIn = true;

      await controller.signIn(
        email: 'test@example.com',
        password: 'incorrect-password',
      );

      expect(controller.errorMessage, isNotNull);

      controller.clearResult();

      expect(controller.lastResult, isNull);

      expect(controller.errorMessage, isNull);
    });

    // TEST 12
    test('Unexpected exception clears loading state', () async {
      service.throwOnSignIn = true;

      final result = await controller.signIn(
        email: 'test@example.com',
        password: 'ExamplePassword123!',
      );

      expect(result.isFailure, isTrue);

      expect(result.errorCode, 'unknown');

      expect(controller.isLoading, isFalse);
    });

    // TEST 13
    test('Session stream failure is unavailable', () async {
      service.emitUser(testUser);

      await flushSessionEvents();

      service.emitError();

      await flushSessionEvents();

      expect(controller.sessionStatus, AuthSessionStatus.unavailable);

      expect(controller.isAuthenticated, isFalse);

      expect(controller.currentUser, isNull);
    });

    // TEST 14
    test('Notifies listeners when session changes', () async {
      int notificationCount = 0;

      controller.addListener(() {
        notificationCount++;
      });

      service.emitUser(testUser);

      await flushSessionEvents();

      expect(notificationCount, 1);

      service.emitUser(null);

      await flushSessionEvents();

      expect(notificationCount, 2);
    });
  });
}
