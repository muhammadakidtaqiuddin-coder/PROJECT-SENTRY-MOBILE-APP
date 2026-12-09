class AuthErrorMapper {
  AuthErrorMapper._();

  static String messageForCode(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'Invalid email address or password.';

      case 'email-already-in-use':
        return 'Unable to register with this email. '
            'Try signing in or resetting your password.';

      case 'weak-password':
        return 'Please choose a stronger password.';

      case 'user-disabled':
        return 'Unable to sign in to this account. '
            'Please contact support.';

      case 'too-many-requests':
        return 'Too many attempts. '
            'Please try again later.';

      case 'network-request-failed':
        return 'Unable to connect. Check your '
            'internet connection and try again.';

      case 'operation-not-allowed':
        return 'This authentication method '
            'is currently unavailable.';

      case 'requires-recent-login':
        return 'Please sign in again before '
            'performing this action.';

      case 'missing-email':
        return 'Email address is required.';

      case 'missing-password':
        return 'Password is required.';

      case 'no-current-user':
        return 'No active account session was found.';

      case 'operation-in-progress':
        return 'Another authentication operation '
            'is already in progress.';

      case 'controller-disposed':
        return 'The authentication session '
            'is no longer available.';

      default:
        return 'Authentication could not be completed. '
            'Please try again.';
    }
  }
}
