/// Converts profile operation errors into safe application messages.
class ProfileErrorMapper {
  const ProfileErrorMapper._();

  static String getMessage(String code) {
    switch (code) {
      case 'unauthenticated':
        return 'Please sign in to continue.';

      case 'permission-denied':
        return 'You do not have permission to access this profile.';

      case 'invalid-display-name':
        return 'Display name must contain between 2 and 50 characters.';

      case 'already-exists':
        return 'Your profile already exists.';

      case 'not-found':
        return 'Your profile could not be found.';

      case 'unavailable':
      case 'network-request-failed':
        return 'Unable to connect. Check your internet connection '
            'and try again.';

      case 'deadline-exceeded':
        return 'The request took too long. Please try again.';

      case 'resource-exhausted':
        return 'The service is temporarily busy. Please try again later.';

      case 'invalid-profile-data':
        return 'Your profile could not be loaded correctly.';

      case 'session-changed':
        return 'Your session has changed. Please try again.';

      case 'operation-in-progress':
        return 'A profile operation is already in progress. '
            'Please wait.';

      case 'identity-allocation-failed':
        return 'A SENTRY ID could not be allocated. '
            'Please try again.';

      case 'invalid-directory-data':
        return 'Your SENTRY identity could not be loaded correctly.';

      case 'identity-mismatch':
        return 'Your SENTRY identity could not be verified. '
            'Please try again.';

      case 'committed-refresh-required':
        return 'Change saved. Refresh to confirm the latest information.';
      default:
        return 'The profile operation could not be completed. '
            'Please try again.';
    }
  }
}
