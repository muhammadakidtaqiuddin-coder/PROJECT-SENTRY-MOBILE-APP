import '../models/message.dart';
import '../models/messaging_result.dart';

/// Opaque continuation token issued by a message service.
///
/// Implementations must reject cursors belonging to another
/// service instance, conversation, account or invalidated
/// authentication session.
abstract interface class MessageCursor {}

/// Immutable page of confirmed messages belonging to
/// one canonical conversation.
final class MessagePage {
  MessagePage({
    required this.conversationId,
    required Iterable<Message> messages,
    this.nextCursor,
  }) : messages = List<Message>.unmodifiable(messages) {
    if (!Message.isValidConversationId(conversationId)) {
      throw ArgumentError('Invalid parent conversation identifier.');
    }

    final count = this.messages.length;

    if (count > MessageService.pageSize) {
      throw ArgumentError('Message page exceeds the supported size.');
    }

    final isFullPage = count == MessageService.pageSize;
    final hasCursor = nextCursor != null;

    if (isFullPage != hasCursor) {
      throw ArgumentError('Invalid message page continuation.');
    }

    final seenIds = <String>{};

    for (var index = 0; index < count; index++) {
      final message = this.messages[index];

      if (message.conversationId != conversationId) {
        throw ArgumentError('Message belongs to another conversation.');
      }

      if (!seenIds.add(message.id)) {
        throw ArgumentError('Duplicate message identifier in page.');
      }

      if (index == 0) {
        continue;
      }

      final previous = this.messages[index - 1];

      final timestampOrder = previous.createdAt.compareTo(message.createdAt);

      if (timestampOrder < 0 ||
          (timestampOrder == 0 && previous.id.compareTo(message.id) < 0)) {
        throw ArgumentError('Invalid message page ordering.');
      }
    }
  }

  /// Canonical conversation identifier shared by all records.
  final String conversationId;

  /// Confirmed messages ordered from newest to oldest.
  final List<Message> messages;

  /// Continuation token for loading an older page.
  ///
  /// Its presence indicates that additional records may exist.
  /// It does not guarantee that another page contains records.
  final MessageCursor? nextCursor;

  bool get isEmpty => messages.isEmpty;

  bool get mayHaveMore => nextCursor != null;
}

/// Public contract for Firebase-backed message operations.
///
/// Implementations must derive the authenticated sender UID
/// internally and preserve Firestore authorization boundaries.
abstract class MessageService {
  /// Maximum number of messages returned by one history query.
  static const int pageSize = 50;

  /// Sends a plain-text message within an existing conversation.
  ///
  /// The caller must allocate one stable message identifier
  /// for each logical send and reuse it during reconciliation.
  ///
  /// Implementations must:
  ///
  /// - Validate the authenticated session.
  /// - Validate conversation identity and membership.
  /// - Validate the supplied message identifier and text.
  /// - Preserve the original message text.
  /// - Derive sender identity from authentication.
  /// - Use server-authoritative creation timestamps.
  /// - Atomically create the message and update parent activity.
  /// - Return confirmed persisted message data.
  ///
  /// An existing message may be reconciled only when its
  /// identity, sender, type and text match the logical send.
  ///
  /// An existing message with conflicting data must not
  /// be overwritten.
  ///
  /// A pending or uncertain write must not be reported
  /// as confirmed success.
  Future<MessagingResult<Message>> sendTextMessage({
    required String conversationId,
    required String messageId,
    required String text,
  });

  /// Retrieves a confirmed message from an existing conversation.
  ///
  /// Access requires authenticated conversation membership.
  ///
  /// Permission denial must not be interpreted as proof
  /// that the requested message does not exist.
  Future<MessagingResult<Message>> getMessage({
    required String conversationId,
    required String messageId,
  });

  /// Retrieves a bounded page of confirmed conversation history.
  ///
  /// Messages are ordered by:
  ///
  /// 1. createdAt descending.
  /// 2. Document identifier descending.
  ///
  /// A null cursor requests the newest page.
  ///
  /// A continuation cursor requests an older page and must
  /// belong to the same conversation and active session.
  Future<MessagingResult<MessagePage>> listMessages({
    required String conversationId,
    MessageCursor? after,
  });

  /// Observes the newest confirmed page of conversation messages.
  ///
  /// Cache-only and pending-write snapshots must not be
  /// presented as confirmed server state.
  ///
  /// Observations must terminate when their authentication
  /// session becomes invalid.
  ///
  /// Combining the live page with older history is the
  /// responsibility of the messaging controller layer.
  Stream<MessagingResult<MessagePage>> watchMessages({
    required String conversationId,
  });
}
