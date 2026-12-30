/// Maps messaging operation failures to controlled user-facing
/// descriptions without exposing raw Firebase exception messages.
final class MessagingErrorMapper {
  const MessagingErrorMapper._();

  static String getMessage(String code) {
    switch (code) {
      case 'unauthenticated':
        return 'Please sign in to continue.';

      case 'permission-denied':
        return 'You do not have permission to access this conversation.';

      case 'invalid-sentry-id':
        return 'The selected SENTRY ID is invalid.';

      case 'invalid-conversation-id':
        return 'The conversation identifier is invalid.';

      case 'self-conversation':
        return 'You cannot start a conversation with yourself.';

      case 'identity-not-registered':
        return 'Your SENTRY identity is not ready. Please try again.';

      case 'user-not-found':
        return 'The selected user could not be found.';

      case 'contact-required':
        return 'Add this user as a contact before starting a conversation.';

      case 'identity-mismatch':
        return 'The participant identity could not be verified.';

      case 'invalid-profile-data':
        return 'The user profile could not be loaded correctly.';

      case 'invalid-directory-data':
        return 'The user information could not be loaded correctly.';

      case 'invalid-contact-data':
        return 'The contact information could not be loaded correctly.';

      case 'invalid-conversation-data':
        return 'The conversation information could not be loaded correctly.';

      case 'invalid-message-data':
        return 'The message information could not be loaded correctly.';

      case 'invalid-message-id':
        return 'The message identifier is invalid.';

      case 'invalid-message-text':
        return 'Enter a valid message within the supported length limit.';

      case 'message-not-found':
        return 'The requested message could not be found.';

      case 'message-id-conflict':
        return 'The message identifier is already in use. Refresh before retrying.';

      case 'invalid-message-cursor':
        return 'Refresh the message history before loading more.';

      case 'not-found':
        return 'The requested conversation could not be found.';

      case 'invalid-cursor':
        return 'The conversation list must be refreshed before loading more.';

      case 'session-changed':
        return 'Your account session has changed. Please try again.';

      case 'operation-in-progress':
        return 'A messaging operation is already in progress.';

      case 'unavailable':
      case 'network-request-failed':
        return 'Unable to connect. Check your internet connection and try again.';

      case 'deadline-exceeded':
        return 'The messaging operation timed out. Please try again.';

      case 'resource-exhausted':
        return 'The messaging service is temporarily busy.';

      case 'aborted':
        return 'The messaging operation was interrupted.';

      case 'cancelled':
        return 'The messaging operation was cancelled.';

      case 'failed-precondition':
        return 'The messaging service is not ready. Please try again later.';

      case 'committed-refresh-required':
        return 'Change saved. Refresh to confirm the latest information.';

      case 'unknown-commit-outcome':
        return 'The operation outcome could not be confirmed. Refresh before retrying.';

      default:
        return 'The messaging operation could not be completed. Please try again.';
    }
  }
}
