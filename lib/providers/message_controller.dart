import 'dart:async';

import '../core/utils/message_id_generator.dart';
import '../core/utils/messaging_history.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../models/messaging_result.dart';
import '../models/messaging_state.dart';
import '../models/pending_message.dart';
import '../services/message_service.dart';
import 'messaging_controller_contracts.dart';

typedef _SendKey = ({String conversationId, String messageId});

final class _PendingOperation {
  Message? confirmed;
  bool conflict = false;
}

/// Reactive confirmed message history and local logical sends.
/// The injected service is borrowed, not owned.
final class MessageController extends MessageControllerContract {
  MessageController(
    this._service, {
    String Function()? idGenerator,
    DateTime Function()? now,
  }) : _idGenerator = idGenerator ?? MessageIdGenerator.generate,
       _now = now ?? DateTime.now;

  final MessageService _service;
  final String Function() _idGenerator;
  final DateTime Function() _now;
  final _history = MessagingHistory<Message, MessageCursor>(
    idOf: (item) => item.id,
    compare: _compare,
    immutableRecords: true,
  );
  String? _activeUid;
  Conversation? _conversation;
  bool _disposed = false;
  int _sessionGeneration = 0;
  int _selectionGeneration = 0;
  int _viewGeneration = 0;
  int _pageRevision = 0;
  StreamSubscription<MessagingResult<MessagePage>>? _subscription;

  /// Confirmed results not yet observed in the contiguous history.
  final _localConfirmed = <String, Message>{};
  final _pending = <_SendKey, PendingMessage>{};
  final _operations = <_SendKey, _PendingOperation>{};
  MessagingListState<Message> _state = MessagingListState<Message>();

  @override
  String? get activeUid => _activeUid;
  @override
  String? get conversationId => _conversation?.id;
  @override
  MessagingListState<Message> get state => _state;
  @override
  List<PendingMessage> get pendingMessages {
    final id = conversationId;
    if (id == null) {
      return const [];
    }
    return List<PendingMessage>.unmodifiable(
      _pending.values.where((message) => message.conversationId == id),
    );
  }

  void _publish(MessagingListState<Message> next) {
    if (_disposed) {
      return;
    }
    _state = next;
    notifyListeners();
  }

  MessagingResult<Message> _failure(String code) =>
      MessagingResult<Message>.failure(code);

  bool _isSessionCurrent(int generation) =>
      !_disposed && _activeUid != null && _sessionGeneration == generation;

  bool _isViewCurrent(int session, int view) =>
      _isSessionCurrent(session) &&
      _conversation != null &&
      _viewGeneration == view;

  bool _isPageCurrent(int session, int view, int revision) =>
      _isViewCurrent(session, view) && _pageRevision == revision;

  bool _isOperationCurrent(
    int session,
    _SendKey key,
    _PendingOperation operation,
  ) => _isSessionCurrent(session) && identical(_operations[key], operation);

  bool _isSessionFailure(String? code) =>
      code == 'session-changed' || code == 'unauthenticated';

  Future<void> _cancel(
    StreamSubscription<MessagingResult<MessagePage>>? subscription,
  ) async {
    try {
      await subscription?.cancel();
    } catch (_) {
      // Obsolete subscriptions cannot publish under a new generation.
    }
  }

  StreamSubscription<MessagingResult<MessagePage>>? _detachView() {
    final previous = _subscription;
    _subscription = null;
    _viewGeneration++;
    _pageRevision++;
    _history.clear();
    _localConfirmed.clear();
    return previous;
  }

  void _resetSession(String? uid, {String? errorCode}) {
    _sessionGeneration++;
    _selectionGeneration++;
    _activeUid = uid;
    _conversation = null;
    _pending.clear();
    _operations.clear();
    unawaited(_cancel(_detachView()));
    _publish(
      errorCode == null
          ? MessagingListState<Message>()
          : MessagingListState<Message>(
              status: MessagingLoadStatus.failed,
              errorCode: errorCode,
            ),
    );
  }

  @override
  void activateSession(String? uid) {
    if (_disposed) {
      return;
    }
    final nextUid = uid != null && Conversation.isValidParticipantUid(uid)
        ? uid
        : null;
    if (nextUid == _activeUid) {
      return;
    }
    _resetSession(nextUid);
  }

  @override
  Future<void> openConversation(Conversation conversation) async {
    if (_disposed) {
      return;
    }
    _selectionGeneration++;
    final uid = _activeUid;
    if (uid == null || !conversation.containsParticipant(uid)) {
      _conversation = null;
      unawaited(_cancel(_detachView()));
      _publish(
        MessagingListState<Message>(
          status: MessagingLoadStatus.failed,
          errorCode: uid == null ? 'unauthenticated' : 'permission-denied',
        ),
      );
      return;
    }
    _conversation = conversation;
    await refresh();
  }

  @override
  void closeConversation() {
    if (_disposed) {
      return;
    }
    _selectionGeneration++;
    _conversation = null;
    unawaited(_cancel(_detachView()));
    // Pending sends stay isolated by conversation within this session.
    _publish(MessagingListState<Message>());
  }

  static int _compare(Message first, Message second) {
    final time = second.createdAt.compareTo(first.createdAt);
    return time == 0 ? second.id.compareTo(first.id) : time;
  }

  bool _validMessage(Message message, Conversation conversation) =>
      message.conversationId == conversation.id &&
      conversation.containsParticipant(message.senderUid);

  bool _validPage(MessagePage page, Conversation conversation) {
    if (page.conversationId != conversation.id) {
      return false;
    }
    for (final message in page.messages) {
      final local = _localConfirmed[message.id];
      if (!_validMessage(message, conversation) ||
          (local != null && local != message)) {
        return false;
      }
    }
    return true;
  }

  void _publishReady({bool loadingMore = false, String? errorCode}) {
    final records = _history.items;
    final merged = <String, Message>{
      for (final message in records) message.id: message,
    };
    for (final message in _localConfirmed.values) {
      final insideLoadedRange =
          _history.nextCursor == null ||
          records.isEmpty ||
          _compare(message, records.last) <= 0;
      if (insideLoadedRange) {
        merged[message.id] = message;
      }
    }
    final items = merged.values.toList()..sort(_compare);
    _publish(
      MessagingListState<Message>(
        status: MessagingLoadStatus.ready,
        items: items,
        isLoadingMore: loadingMore,
        mayHaveMore: _history.nextCursor != null,
        hasHistoryGap: _history.hasHistoryGap,
        errorCode: errorCode,
      ),
    );
  }

  void _notifyPending(_SendKey key) {
    if (_disposed || conversationId != key.conversationId) {
      return;
    }
    if (_state.isReady) {
      _publishReady(
        loadingMore: _state.isLoadingMore,
        errorCode: _state.errorCode,
      );
    } else {
      notifyListeners();
    }
  }

  _SendKey _key(PendingMessage message) =>
      (conversationId: message.conversationId, messageId: message.id);

  PendingMessage _markConflict(PendingMessage pending) =>
      PendingMessage.sending(
        id: pending.id,
        conversationId: pending.conversationId,
        senderUid: pending.senderUid,
        text: pending.text,
        localCreatedAt: pending.localCreatedAt,
      ).withSendFailure('message-id-conflict');

  void _reconcileObserved(Message message) {
    final key = (conversationId: message.conversationId, messageId: message.id);
    final pending = _pending[key];
    if (pending == null) {
      return;
    }
    final operation = _operations[key];
    if (pending.matchesConfirmed(message)) {
      _pending.remove(key);
      operation?.confirmed = message;
    } else {
      _pending[key] = _markConflict(pending);
      if (operation != null) {
        operation.conflict = true;
        operation.confirmed = null;
      }
    }
  }

  void _failView(int session, int view, String code) {
    if (!_isViewCurrent(session, view)) {
      return;
    }
    if (_isSessionFailure(code)) {
      _resetSession(null, errorCode: code);
      return;
    }
    if (code == 'permission-denied') {
      final id = conversationId;
      _pending.removeWhere((key, _) => key.conversationId == id);
      _operations.removeWhere((key, _) => key.conversationId == id);
      _conversation = null;
      _selectionGeneration++;
    }
    unawaited(_cancel(_detachView()));
    _publish(
      MessagingListState<Message>(
        status: MessagingLoadStatus.failed,
        errorCode: code,
      ),
    );
  }

  void _receivePage(
    int session,
    int view,
    MessagingResult<MessagePage> result,
  ) {
    if (!_isViewCurrent(session, view)) {
      return;
    }
    if (result.isFailure) {
      _failView(session, view, result.errorCode ?? 'unknown');
      return;
    }
    final page = result.data!;
    try {
      if (!_validPage(page, _conversation!)) {
        throw const FormatException('Invalid message membership or identity.');
      }
      final changed = _history.replaceHead(page.messages, page.nextCursor);
      for (final message in page.messages) {
        _reconcileObserved(message);
        _localConfirmed.remove(message.id);
      }
      if (changed) {
        _pageRevision++;
        _publishReady();
      } else {
        _publishReady(
          loadingMore: _state.isLoadingMore,
          errorCode: _state.errorCode,
        );
      }
    } on FormatException {
      _failView(session, view, 'invalid-message-data');
    }
  }

  @override
  Future<void> refresh() async {
    final conversation = _conversation;
    if (_disposed || _activeUid == null || conversation == null) {
      return;
    }
    final session = _sessionGeneration;
    final previous = _detachView();
    final view = _viewGeneration;
    _publish(MessagingListState<Message>(status: MessagingLoadStatus.loading));
    await _cancel(previous);
    if (!_isViewCurrent(session, view)) {
      return;
    }
    try {
      final subscription = _service
          .watchMessages(conversationId: conversation.id)
          .listen(
            (result) => _receivePage(session, view, result),
            onError: (Object error, StackTrace stack) {
              _failView(session, view, 'unknown');
            },
            onDone: () => _failView(session, view, 'unavailable'),
          );
      if (!_isViewCurrent(session, view)) {
        await _cancel(subscription);
        return;
      }
      _subscription = subscription;
    } catch (_) {
      _failView(session, view, 'unknown');
    }
  }

  void _paginationFailure(int session, int view, String code) {
    if (_isSessionFailure(code) || code == 'permission-denied') {
      _failView(session, view, code);
    } else {
      _publishReady(errorCode: code);
    }
  }

  @override
  Future<void> loadMore() async {
    final cursor = _history.nextCursor;
    final conversation = _conversation;
    if (_disposed ||
        _activeUid == null ||
        conversation == null ||
        cursor == null ||
        !_state.canLoadMore) {
      return;
    }
    final session = _sessionGeneration;
    final view = _viewGeneration;
    final revision = _pageRevision;
    _publishReady(loadingMore: true);
    if (!_isPageCurrent(session, view, revision)) {
      return;
    }
    try {
      final result = await _service.listMessages(
        conversationId: conversation.id,
        after: cursor,
      );
      if (!_isPageCurrent(session, view, revision)) {
        return;
      }
      if (result.isFailure) {
        _paginationFailure(session, view, result.errorCode ?? 'unknown');
        return;
      }
      final page = result.data!;
      if (!_validPage(page, conversation)) {
        throw const FormatException('Invalid message membership or identity.');
      }
      _history.append(page.messages, page.nextCursor);
      for (final message in page.messages) {
        _reconcileObserved(message);
        _localConfirmed.remove(message.id);
      }
      _publishReady();
    } on FormatException {
      if (_isPageCurrent(session, view, revision)) {
        _paginationFailure(session, view, 'invalid-message-data');
      }
    } catch (_) {
      if (_isPageCurrent(session, view, revision)) {
        _paginationFailure(session, view, 'unknown');
      }
    }
  }

  String? _operationPrecondition() {
    if (_disposed) {
      return 'session-changed';
    }
    if (_activeUid == null) {
      return 'unauthenticated';
    }
    if (_conversation == null) {
      return 'not-found';
    }
    if (!_state.isReady) {
      return 'failed-precondition';
    }
    return null;
  }

  String? _allocateMessageId(String conversationId) {
    final records = _history.items;
    for (var attempt = 0; attempt < 5; attempt++) {
      final id = _idGenerator();
      if (!Conversation.isValidMessageId(id)) {
        continue;
      }
      final key = (conversationId: conversationId, messageId: id);
      if (!_pending.containsKey(key) &&
          !_operations.containsKey(key) &&
          !_localConfirmed.containsKey(id) &&
          !records.any((message) => message.id == id)) {
        return id;
      }
    }
    return null;
  }

  MessagingResult<Message>? _observedOutcome(_PendingOperation operation) {
    if (operation.conflict) {
      return _failure('message-id-conflict');
    }
    final confirmed = operation.confirmed;
    return confirmed == null
        ? null
        : MessagingResult<Message>.success(confirmed);
  }

  void _recordSendFailure(_SendKey key, String code) {
    final pending = _pending[key];
    if (pending != null && pending.isSending) {
      _pending[key] = pending.withSendFailure(code);
    }
  }

  MessagingResult<Message> _acceptConfirmed({
    required _SendKey key,
    required PendingMessage pending,
    required Conversation conversation,
    required Message message,
  }) {
    if (message.id != pending.id || !_validMessage(message, conversation)) {
      _recordSendFailure(key, 'invalid-message-data');
      return _failure('invalid-message-data');
    }
    if (!pending.matchesConfirmed(message)) {
      _pending[key] = _markConflict(pending);
      return _failure('message-id-conflict');
    }
    if (conversationId == conversation.id) {
      final records = _history.items;
      final existing = records.where((item) => item.id == message.id);
      final local = _localConfirmed[message.id];
      if (existing.any((item) => item != message) ||
          (local != null && local != message)) {
        _recordSendFailure(key, 'invalid-message-data');
        return _failure('invalid-message-data');
      }
      if (existing.isEmpty) {
        _localConfirmed[message.id] = message;
      }
    }
    _reconcileObserved(message);
    return MessagingResult<Message>.success(message);
  }

  Future<MessagingResult<Message>> _executePending({
    required PendingMessage pending,
    required Conversation conversation,
    required _SendKey key,
    required _PendingOperation operation,
    required int session,
    required bool reconcileFirst,
    required bool resendAfterAbsence,
  }) async {
    if (!_isOperationCurrent(session, key, operation)) {
      return _failure('session-changed');
    }
    final observedBefore = _observedOutcome(operation);
    if (observedBefore != null) {
      return observedBefore;
    }
    var current = pending;
    if (reconcileFirst) {
      final read = await _service.getMessage(
        conversationId: current.conversationId,
        messageId: current.id,
      );
      if (!_isOperationCurrent(session, key, operation)) {
        return _failure('session-changed');
      }
      if (_isSessionFailure(read.errorCode)) {
        _resetSession(null, errorCode: read.errorCode);
        return _failure('session-changed');
      }
      final observed = _observedOutcome(operation);
      if (observed != null) {
        return observed;
      }
      if (read.isSuccess) {
        return _acceptConfirmed(
          key: key,
          pending: current,
          conversation: conversation,
          message: read.data!,
        );
      }
      if (!resendAfterAbsence || read.errorCode != 'message-not-found') {
        return read;
      }
      current = current.beginRetry(absenceConfirmed: true);
      _pending[key] = current;
      _notifyPending(key);
      if (!_isOperationCurrent(session, key, operation)) {
        return _failure('session-changed');
      }
      final observedAfterRetry = _observedOutcome(operation);
      if (observedAfterRetry != null) {
        return observedAfterRetry;
      }
    }
    final result = await _service.sendTextMessage(
      conversationId: current.conversationId,
      messageId: current.id,
      text: current.text,
    );
    if (!_isOperationCurrent(session, key, operation)) {
      return _failure('session-changed');
    }
    if (_isSessionFailure(result.errorCode)) {
      _resetSession(null, errorCode: result.errorCode);
      return _failure('session-changed');
    }
    final observed = _observedOutcome(operation);
    if (observed != null) {
      return observed;
    }
    if (result.isSuccess) {
      return _acceptConfirmed(
        key: key,
        pending: current,
        conversation: conversation,
        message: result.data!,
      );
    }
    _recordSendFailure(key, result.errorCode ?? 'unknown');
    return result;
  }

  Future<MessagingResult<Message>> _runPending({
    required PendingMessage pending,
    required Conversation conversation,
    bool reconcileFirst = false,
    bool resendAfterAbsence = false,
  }) async {
    final key = _key(pending);
    if (_operations.containsKey(key)) {
      return _failure('operation-in-progress');
    }
    final session = _sessionGeneration;
    final selection = _selectionGeneration;
    final operation = _PendingOperation();
    _operations[key] = operation;
    _pending[key] = pending;
    _notifyPending(key);
    MessagingResult<Message> result;
    try {
      result = await _executePending(
        pending: pending,
        conversation: conversation,
        key: key,
        operation: operation,
        session: session,
        reconcileFirst: reconcileFirst,
        resendAfterAbsence: resendAfterAbsence,
      );
    } catch (_) {
      if (_isOperationCurrent(session, key, operation)) {
        final observed = _observedOutcome(operation);
        if (observed != null) {
          result = observed;
        } else {
          _recordSendFailure(key, 'unknown');
          result = _failure('unknown');
        }
      } else {
        result = _failure('session-changed');
      }
    } finally {
      if (identical(_operations[key], operation)) {
        _operations.remove(key);
        _notifyPending(key);
      }
    }
    if (!_isSessionCurrent(session) || selection != _selectionGeneration) {
      return _failure('session-changed');
    }
    return result;
  }

  @override
  Future<MessagingResult<Message>> sendText({required String text}) async {
    final precondition = _operationPrecondition();
    if (precondition != null) {
      return _failure(precondition);
    }
    if (!Message.isValidText(text)) {
      return _failure('invalid-message-text');
    }
    final conversation = _conversation!;
    try {
      final id = _allocateMessageId(conversation.id);
      if (id == null) {
        return _failure('invalid-message-id');
      }
      final pending = PendingMessage.sending(
        id: id,
        conversationId: conversation.id,
        senderUid: _activeUid!,
        text: text,
        localCreatedAt: _now(),
      );
      return await _runPending(pending: pending, conversation: conversation);
    } catch (_) {
      return _failure('unknown');
    }
  }

  @override
  Future<MessagingResult<Message>> retrySend({
    required String messageId,
  }) async {
    final precondition = _operationPrecondition();
    if (precondition != null) {
      return _failure(precondition);
    }
    final conversation = _conversation!;
    final key = (conversationId: conversation.id, messageId: messageId);
    if (_operations.containsKey(key)) {
      return _failure('operation-in-progress');
    }
    final pending = _pending[key];
    if (pending == null) {
      return _failure('message-not-found');
    }
    if (pending.isSending) {
      return _failure('operation-in-progress');
    }
    if (pending.hasConflict) {
      return _failure('message-id-conflict');
    }
    if (pending.isCommittedUnconfirmed) {
      return _failure('committed-refresh-required');
    }
    if (pending.isUncertain) {
      return _runPending(
        pending: pending,
        conversation: conversation,
        reconcileFirst: true,
        resendAfterAbsence: true,
      );
    }
    return _runPending(
      pending: pending.beginRetry(),
      conversation: conversation,
    );
  }

  @override
  Future<MessagingResult<Message>> reconcileSend({
    required String messageId,
  }) async {
    final precondition = _operationPrecondition();
    if (precondition != null) {
      return _failure(precondition);
    }
    final conversation = _conversation!;
    final key = (conversationId: conversation.id, messageId: messageId);
    if (_operations.containsKey(key)) {
      return _failure('operation-in-progress');
    }
    final pending = _pending[key];
    if (pending == null) {
      return _failure('message-not-found');
    }
    if (pending.isSending) {
      return _failure('operation-in-progress');
    }
    if (pending.hasConflict) {
      return _failure('message-id-conflict');
    }
    return _runPending(
      pending: pending,
      conversation: conversation,
      reconcileFirst: true,
    );
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _sessionGeneration++;
    _selectionGeneration++;
    _activeUid = null;
    _conversation = null;
    _pending.clear();
    _operations.clear();
    unawaited(_cancel(_detachView()));
    _state = MessagingListState<Message>();
    super.dispose();
  }
}
