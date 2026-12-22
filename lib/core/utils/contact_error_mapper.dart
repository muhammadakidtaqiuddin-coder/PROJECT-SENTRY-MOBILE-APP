/// Converts contact operation error codes into safe,
/// user-facing messages.
///
/// Raw Firebase exception messages and internal
/// implementation details must not be exposed to users.
class ContactErrorMapper {
  const ContactErrorMapper._();

  static String getMessage(String code) {
    switch (code) {
      case 'unauthenticated':
        return 'Please sign in to continue.';

      case 'permission-denied':
        return 'You do not have permission to perform '
            'this contact operation.';

      case 'invalid-sentry-id':
        return 'Please enter a valid SENTRY ID.';

      case 'invalid-contact-uid':
        return 'The selected contact is invalid.';

      case 'identity-not-registered':
        return 'Your SENTRY identity is not ready. '
            'Please try again.';

      case 'self-contact':
        return 'You cannot add yourself as a contact.';

      case 'already-exists':
        return 'This user is already in your contacts.';

      case 'user-not-found':
        return 'No user was found with this SENTRY ID.';

      case 'not-found':
        return 'The requested contact could not be found.';

      case 'invalid-directory-data':
        return 'The requested user information '
            'could not be loaded correctly.';

      case 'invalid-contact-data':
        return 'The contact information could not '
            'be loaded correctly.';

      case 'identity-mismatch':
        return 'The contact identity could not be verified.';

      case 'session-changed':
        return 'Your account session has changed. '
            'Please try again.';

      case 'operation-in-progress':
        return 'Another contact operation is in progress. '
            'Please wait.';

      case 'unavailable':
      case 'network-request-failed':
        return 'Unable to connect. '
            'Please check your internet connection '
            'and try again.';

      case 'deadline-exceeded':
        return 'The contact operation timed out. '
            'Please try again.';

      case 'resource-exhausted':
        return 'The service is temporarily busy. '
            'Please try again later.';

      case 'aborted':
        return 'The contact operation was interrupted. '
            'Please try again.';

      case 'cancelled':
        return 'The contact operation was cancelled.';

      case 'committed-refresh-required':
        return 'Change saved. Refresh to confirm the latest information.';
      default:
        return 'The contact operation could not be completed. '
            'Please try again.';
    }
  }
}
