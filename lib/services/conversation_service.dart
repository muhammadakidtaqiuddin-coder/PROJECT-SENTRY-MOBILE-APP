import '../models/conversation.dart';
import '../models/messaging_result.dart';

/// Opaque continuation token issued by a conversation service.
///
/// Implementations must reject cursors belonging to another
/// service instance, account or invalidated session.
abstract interface class ConversationCursor {}

/// Immutable page of confirmed conversations.
///
/// A continuation cursor indicates that another page may exist.
/// It does not guarantee that further records are available.
final class ConversationPage {
  ConversationPage({
    required Iterable<Conversation> conversations,
    this.nextCursor,
  }) : conversations = List<Conversation>.unmodifiable(conversations) {
    final count = this.conversations.length;

    if (count > ConversationService.pageSize) {
      throw ArgumentError('Conversation page exceeds the supported size.');
    }

    final isFullPage = count == ConversationService.pageSize;
    final hasCursor = nextCursor != null;

    if (isFullPage != hasCursor) {
      throw ArgumentError('Invalid conversation page continuation.');
    }
  }

  final List<Conversation> conversations;

  final ConversationCursor? nextCursor;

  bool get isEmpty => conversations.isEmpty;

  bool get mayHaveMore => nextCursor != null;
}

/// Defines the Firebase-backed conversation operations supported
/// by PROJECT SENTRY.
///
/// Implementations must obtain the current account UID from
/// the authenticated session rather than trusting caller input.
abstract class ConversationService {
  /// Maximum number of conversations returned by one query.
  static const int pageSize = 30;

  /// Retrieves or initializes the canonical direct conversation
  /// with the specified registered SENTRY identity.
  ///
  /// New conversation creation requires a valid saved contact.
  /// Existing membership does not depend on retaining that contact.
  ///
  /// Implementations must return confirmed server state.
  Future<MessagingResult<Conversation>> getOrCreateDirectConversation({
    required String sentryId,
  });

  /// Retrieves a confirmed conversation by its canonical identifier.
  ///
  /// Access requires authenticated membership.
  /// Permission denial must not be interpreted as proof of absence.
  Future<MessagingResult<Conversation>> getConversation({
    required String conversationId,
  });

  /// Retrieves a bounded page of the authenticated account's
  /// conversations.
  ///
  /// Results are ordered by updatedAt descending, followed by
  /// document identifier descending.
  ///
  /// A null cursor requests the initial page.
  Future<MessagingResult<ConversationPage>> listConversations({
    ConversationCursor? after,
  });

  /// Observes the latest confirmed conversation page.
  ///
  /// Cache-only and pending-write snapshots must not be presented
  /// as confirmed server state.
  ///
  /// Observations must not deliver data belonging to an invalidated
  /// authentication session.
  Stream<MessagingResult<ConversationPage>> watchConversations();
}
