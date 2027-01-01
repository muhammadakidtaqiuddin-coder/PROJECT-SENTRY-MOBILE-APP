import '../core/utils/messaging_error_mapper.dart';
import 'conversation.dart';
import 'message.dart';

/// Lifecycle of a local logical message send.
///
/// Confirmed messages are represented by the Message
/// domain model rather than a pending status.
enum PendingMessageStatus { sending, failed, uncertain, committedUnconfirmed }

/// Immutable local representation of a logical send.
///
/// The original identifier, sender, conversation and text
/// are retained throughout retries and reconciliation.
final class PendingMessage {
  factory PendingMessage.sending({
    required String id,
    required String conversationId,
    required String senderUid,
    required String text,
    required DateTime localCreatedAt,
  }) {
    if (!Conversation.isValidMessageId(id)) {
      throw const FormatException('Invalid pending message identifier.');
    }

    if (!Message.isValidConversationId(conversationId)) {
      throw const FormatException('Invalid pending conversation identifier.');
    }

    if (!Conversation.isValidParticipantUid(senderUid)) {
      throw const FormatException('Invalid pending message sender.');
    }

    if (!Message.isValidText(text)) {
      throw const FormatException('Invalid pending message text.');
    }

    return PendingMessage._(
      id: id,
      conversationId: conversationId,
      senderUid: senderUid,
      text: text,
      localCreatedAt: localCreatedAt.toUtc(),
      status: PendingMessageStatus.sending,
    );
  }

  const PendingMessage._({
    required this.id,
    required this.conversationId,
    required this.senderUid,
    required this.text,
    required this.localCreatedAt,
    required this.status,
    this.errorCode,
  });

  final String id;

  final String conversationId;

  final String senderUid;

  final String text;

  /// Local presentation timestamp only.
  ///
  /// Never use this timestamp as the authoritative
  /// Firestore message creation timestamp.
  final DateTime localCreatedAt;

  final PendingMessageStatus status;

  final String? errorCode;

  bool get isSending => status == PendingMessageStatus.sending;

  bool get isFailed => status == PendingMessageStatus.failed;

  bool get isUncertain => status == PendingMessageStatus.uncertain;

  bool get isCommittedUnconfirmed =>
      status == PendingMessageStatus.committedUnconfirmed;

  bool get requiresReconciliation => isUncertain || isCommittedUnconfirmed;

  bool get hasConflict => errorCode == 'message-id-conflict';

  String? get errorMessage {
    final code = errorCode;

    return code == null ? null : MessagingErrorMapper.getMessage(code);
  }

  /// Only explicitly classified rejection codes are
  /// considered definitive send failures.
  ///
  /// Unrecognized outcomes are treated conservatively.
  static const _definitiveFailures = {
    'unauthenticated',
    'permission-denied',
    'identity-not-registered',
    'invalid-conversation-id',
    'invalid-message-id',
    'invalid-message-text',
    'invalid-argument',
    'failed-precondition',
    'not-found',
    'message-id-conflict',
  };

  /// Records a service failure without modifying the
  /// original logical message identity or payload.
  PendingMessage withSendFailure(String code) {
    if (!isSending) {
      throw StateError('Only an active send can record a send failure.');
    }

    if (code.trim().isEmpty) {
      throw ArgumentError('Invalid send failure code.');
    }

    final PendingMessageStatus nextStatus;

    if (code == 'committed-refresh-required') {
      nextStatus = PendingMessageStatus.committedUnconfirmed;
    } else if (_definitiveFailures.contains(code)) {
      nextStatus = PendingMessageStatus.failed;
    } else {
      nextStatus = PendingMessageStatus.uncertain;
    }

    return PendingMessage._(
      id: id,
      conversationId: conversationId,
      senderUid: senderUid,
      text: text,
      localCreatedAt: localCreatedAt,
      status: nextStatus,
      errorCode: code,
    );
  }

  /// Starts an explicit retry using the same identity.
  ///
  /// Uncertain sends require a confirmed absence check
  /// before an explicit retry is permitted.
  ///
  /// An acknowledged commit must only be reconciled,
  /// never submitted as another logical send.
  PendingMessage beginRetry({bool absenceConfirmed = false}) {
    if (isSending || isCommittedUnconfirmed || hasConflict) {
      throw StateError('This message cannot be resubmitted.');
    }

    if (isUncertain && !absenceConfirmed) {
      throw StateError('Reconcile the original message before retrying.');
    }

    return PendingMessage._(
      id: id,
      conversationId: conversationId,
      senderUid: senderUid,
      text: text,
      localCreatedAt: localCreatedAt,
      status: PendingMessageStatus.sending,
    );
  }

  /// Compares a confirmed message with this logical send.
  ///
  /// The server creation timestamp is intentionally not
  /// compared with the local presentation timestamp.
  bool matchesConfirmed(Message message) {
    return message.id == id &&
        message.conversationId == conversationId &&
        message.senderUid == senderUid &&
        message.text == text &&
        message.type == Message.textType;
  }
}
