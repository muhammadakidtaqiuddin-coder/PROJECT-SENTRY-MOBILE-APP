import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/auth_error_mapper.dart';
import '../models/auth_result.dart';
import '../services/auth_service.dart';

class AuthController extends ChangeNotifier {
  AuthController({required this.service}) {
    _subscription = service.authStateChanges.listen(
      _handleAuthStateChanged,
      onError: _handleAuthStateError,
      onDone: _invalidateAuthState,
    );
  }

  final AuthService service;

  late final StreamSubscription<AuthUser?> _subscription;

  AuthUser? _currentUser;

  AuthSessionStatus _sessionStatus = AuthSessionStatus.initialising;

  bool _isLoading = false;

  bool _disposed = false;

  AuthResult? _lastResult;

  // ========================================
  // PUBLIC STATE
  // ========================================

  AuthUser? get currentUser => _currentUser;

  AuthSessionStatus get sessionStatus => _sessionStatus;

  bool get isLoading => _isLoading;

  bool get isAuthenticated =>
      _sessionStatus == AuthSessionStatus.authenticated && _currentUser != null;

  bool get isInitialising => _sessionStatus == AuthSessionStatus.initialising;

  AuthResult? get lastResult => _lastResult;

  String? get errorMessage {
    final result = _lastResult;

    if (result == null || result.isSuccess) {
      return null;
    }

    return result.message;
  }

  // ========================================
  // SESSION MANAGEMENT
  // ========================================

  void _handleAuthStateChanged(AuthUser? user) {
    if (_disposed) {
      return;
    }

    _currentUser = user;

    _sessionStatus = user == null
        ? AuthSessionStatus.unauthenticated
        : AuthSessionStatus.authenticated;

    notifyListeners();
  }

  void _handleAuthStateError(Object error, StackTrace stackTrace) {
    _invalidateAuthState();
  }

  // A terminated authentication source cannot establish a current session.
  void _invalidateAuthState() {
    if (_disposed) {
      return;
    }

    _currentUser = null;

    _sessionStatus = AuthSessionStatus.unavailable;

    notifyListeners();
  }

  // ========================================
  // ERROR RESULT MANAGEMENT
  // ========================================

  AuthResult _failure(String code) {
    return AuthResult.failure(
      code: code,
      description: AuthErrorMapper.messageForCode(code),
    );
  }

  // ========================================
  // AUTHENTICATION OPERATION MANAGEMENT
  // ========================================

  Future<AuthResult> _execute(Future<AuthResult> Function() operation) async {
    if (_disposed) {
      return _failure('controller-disposed');
    }

    if (_isLoading) {
      return _failure('operation-in-progress');
    }

    _isLoading = true;

    _lastResult = null;

    notifyListeners();

    try {
      final result = await operation();

      if (!_disposed) {
        _lastResult = result;
      }

      return result;
    } catch (_) {
      final result = _failure('unknown');

      if (!_disposed) {
        _lastResult = result;
      }

      return result;
    } finally {
      if (!_disposed) {
        _isLoading = false;

        notifyListeners();
      }
    }
  }

  // ========================================
  // ACCOUNT REGISTRATION
  // ========================================

  Future<AuthResult> register({
    required String email,
    required String password,
  }) {
    return _execute(() => service.register(email: email, password: password));
  }

  // ========================================
  // ACCOUNT LOGIN
  // ========================================

  Future<AuthResult> signIn({required String email, required String password}) {
    return _execute(() => service.signIn(email: email, password: password));
  }

  // ========================================
  // PASSWORD RESET
  // ========================================

  Future<AuthResult> sendPasswordReset({required String email}) {
    return _execute(() => service.sendPasswordReset(email: email));
  }

  // ========================================
  // ACCOUNT LOGOUT
  // ========================================

  Future<AuthResult> signOut() {
    return _execute(service.signOut);
  }

  // ========================================
  // CLEAR OPERATION RESULT
  // ========================================

  void clearResult() {
    if (_disposed || _lastResult == null) {
      return;
    }

    _lastResult = null;

    notifyListeners();
  }

  // ========================================
  // LIFECYCLE MANAGEMENT
  // ========================================

  @override
  void dispose() {
    _disposed = true;

    unawaited(_subscription.cancel());

    super.dispose();
  }
}
