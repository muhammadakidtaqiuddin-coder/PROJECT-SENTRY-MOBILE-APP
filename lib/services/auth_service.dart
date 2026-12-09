import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/auth_error_mapper.dart';
import '../models/auth_result.dart';

// ==========================================
// AUTHENTICATION SERVICE CONTRACT
// ==========================================

abstract class AuthService {
  AuthUser? get currentUser;

  Stream<AuthUser?> get authStateChanges;

  Future<AuthResult> register({
    required String email,
    required String password,
  });

  Future<AuthResult> signIn({required String email, required String password});

  Future<AuthResult> sendPasswordReset({required String email});

  Future<AuthResult> signOut();
}

// ==========================================
// FIREBASE AUTHENTICATION IMPLEMENTATION
// ==========================================

class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? firebaseAuth})
    : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _firebaseAuth;

  AuthUser? _mapUser(User? user) {
    if (user == null) {
      return null;
    }

    return AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      emailVerified: user.emailVerified,
    );
  }

  AuthResult _failure(String code) {
    return AuthResult.failure(
      code: code,
      description: AuthErrorMapper.messageForCode(code),
    );
  }

  @override
  AuthUser? get currentUser {
    return _mapUser(_firebaseAuth.currentUser);
  }

  @override
  Stream<AuthUser?> get authStateChanges {
    return _firebaseAuth.authStateChanges().map(_mapUser);
  }

  // ========================================
  // ACCOUNT REGISTRATION
  // ========================================

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
  }) async {
    final normalisedEmail = email.trim();

    if (normalisedEmail.isEmpty) {
      return _failure('missing-email');
    }

    if (password.isEmpty) {
      return _failure('missing-password');
    }

    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: normalisedEmail,
        password: password,
      );

      final user = _mapUser(credential.user);

      if (user == null) {
        return _failure('no-current-user');
      }

      return AuthResult.success(
        user: user,
        message: 'Account created successfully.',
      );
    } on FirebaseAuthException catch (error) {
      return _failure(error.code);
    } catch (_) {
      return _failure('unknown');
    }
  }

  // ========================================
  // ACCOUNT LOGIN
  // ========================================

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final normalisedEmail = email.trim();

    if (normalisedEmail.isEmpty) {
      return _failure('missing-email');
    }

    if (password.isEmpty) {
      return _failure('missing-password');
    }

    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: normalisedEmail,
        password: password,
      );

      final user = _mapUser(credential.user);

      if (user == null) {
        return _failure('no-current-user');
      }

      return AuthResult.success(user: user, message: 'Signed in successfully.');
    } on FirebaseAuthException catch (error) {
      return _failure(error.code);
    } catch (_) {
      return _failure('unknown');
    }
  }

  // ========================================
  // PASSWORD RESET
  // ========================================

  @override
  Future<AuthResult> sendPasswordReset({required String email}) async {
    final normalisedEmail = email.trim();

    if (normalisedEmail.isEmpty) {
      return _failure('missing-email');
    }

    const confirmationMessage =
        'If an account exists for this email, '
        'password reset instructions will be sent.';

    try {
      await _firebaseAuth.sendPasswordResetEmail(email: normalisedEmail);

      return const AuthResult.success(message: confirmationMessage);
    } on FirebaseAuthException catch (error) {
      // Avoid disclosing account existence
      // through the password reset interface.
      if (error.code == 'user-not-found') {
        return const AuthResult.success(message: confirmationMessage);
      }

      return _failure(error.code);
    } catch (_) {
      return _failure('unknown');
    }
  }

  // ========================================
  // ACCOUNT LOGOUT
  // ========================================

  @override
  Future<AuthResult> signOut() async {
    try {
      await _firebaseAuth.signOut();

      return const AuthResult.success(message: 'Signed out successfully.');
    } on FirebaseAuthException catch (error) {
      return _failure(error.code);
    } catch (_) {
      return _failure('unknown');
    }
  }
}
