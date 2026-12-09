enum AuthSessionStatus {
  initialising,
  unauthenticated,
  authenticated,
  unavailable,
}

// ==========================================
// AUTHENTICATED USER
// ==========================================

class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.displayName,
    this.emailVerified = false,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final bool emailVerified;
}

// ==========================================
// AUTHENTICATION OPERATION RESULT
// ==========================================

class AuthResult {
  const AuthResult.success({this.user, this.message})
    : isSuccess = true,
      errorCode = null;

  const AuthResult.failure({required String code, required String description})
    : isSuccess = false,
      user = null,
      errorCode = code,
      message = description;

  final bool isSuccess;

  final AuthUser? user;

  final String? errorCode;

  final String? message;

  bool get isFailure => !isSuccess;
}
