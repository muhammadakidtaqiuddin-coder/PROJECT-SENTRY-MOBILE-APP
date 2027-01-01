import 'dart:async';

import '../core/utils/messaging_history.dart';
import '../models/conversation.dart';
import '../models/messaging_result.dart';
import '../models/messaging_state.dart';
import '../services/conversation_service.dart';
import 'messaging_controller_contracts.dart';

/// Reactive controller for confirmed conversations. Borrows its service.
final class ConversationController extends ConversationControllerContract {
  ConversationController(this._service);

  final ConversationService _service;
  final _history = MessagingHistory<Conversation, ConversationCursor>(
    idOf: (item) => item.id,
    compare: _compare,
    immutableRecords: false,
  );
  String? _activeUid;
  bool _disposed = false;
  int _sessionGeneration = 0;
  int _viewGeneration = 0;
  int _pageRevision = 0;
  Object? _initialization;
  StreamSubscription<MessagingResult<ConversationPage>>? _subscription;
  MessagingListState<Conversation> _state = MessagingListState<Conversation>();

  @override
  String? get activeUid => _activeUid;
  @override
  MessagingListState<Conversation> get state => _state;
  @override
  bool get isInitializingConversation => _initialization != null;

  bool _isSessionCurrent(int generation) =>
      !_disposed && _activeUid != null && generation == _sessionGeneration;

  bool _isViewCurrent(int session, int view) =>
      _isSessionCurrent(session) && view == _viewGeneration;

  bool _isPageCurrent(int session, int view, int revision) =>
      _isViewCurrent(session, view) && revision == _pageRevision;

  void _publish(MessagingListState<Conversation> next) {
    if (_disposed) {
      return;
    }
    _state = next;
    notifyListeners();
  }

  void _publishReady({bool loadingMore = false, String? errorCode}) {
    _publish(
      MessagingListState<Conversation>(
        status: MessagingLoadStatus.ready,
        items: _history.items,
        isLoadingMore: loadingMore,
        mayHaveMore: _history.nextCursor != null,
        hasHistoryGap: _history.hasHistoryGap,
        errorCode: errorCode,
      ),
    );
  }

  Future<void> _cancel(
    StreamSubscription<MessagingResult<ConversationPage>>? subscription,
  ) async {
    try {
      await subscription?.cancel();
    } catch (_) {
      // Generations also prevent obsolete subscriptions from publishing.
    }
  }

  StreamSubscription<MessagingResult<ConversationPage>>? _detachView() {
    final previous = _subscription;
    _subscription = null;
    _viewGeneration++;
    _pageRevision++;
    _history.clear();
    return previous;
  }

  @override
  void activateSession(String? uid) {
    if (_disposed) {
      return;
    }
    final nextUid = uid != null && Conversation.isValidParticipantUid(uid)
        ? uid
        : null;
    if (_activeUid == nextUid) {
      return;
    }
    _sessionGeneration++;
    _activeUid = nextUid;
    _initialization = null;
    unawaited(_cancel(_detachView()));
    if (nextUid == null) {
      _publish(MessagingListState<Conversation>());
    } else {
      unawaited(refresh());
    }
  }

  static int _compare(Conversation first, Conversation second) {
    final time = second.updatedAt.compareTo(first.updatedAt);
    return time == 0 ? second.id.compareTo(first.id) : time;
  }

  bool _validPage(ConversationPage page) {
    final uid = _activeUid;
    return uid != null &&
        page.conversations.every((item) => item.containsParticipant(uid));
  }

  bool _isSessionFailure(String? code) =>
      code == 'session-changed' || code == 'unauthenticated';

  void _failView(int session, int view, String code) {
    if (!_isViewCurrent(session, view)) {
      return;
    }
    if (_isSessionFailure(code)) {
      _sessionGeneration++;
      _activeUid = null;
      _initialization = null;
    }
    unawaited(_cancel(_detachView()));
    _publish(
      MessagingListState<Conversation>(
        status: MessagingLoadStatus.failed,
        errorCode: code,
      ),
    );
  }

  void _receivePage(
    int session,
    int view,
    MessagingResult<ConversationPage> result,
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
      if (!_validPage(page)) {
        throw const FormatException('Invalid conversation membership.');
      }
      if (!_history.replaceHead(page.conversations, page.nextCursor)) {
        return;
      }
      _pageRevision++;
      _publishReady();
    } on FormatException {
      _failView(session, view, 'invalid-conversation-data');
    }
  }

  @override
  Future<void> refresh() async {
    if (_disposed || _activeUid == null) {
      return;
    }
    final session = _sessionGeneration;
    final previous = _detachView();
    final view = _viewGeneration;
    _publish(
      MessagingListState<Conversation>(status: MessagingLoadStatus.loading),
    );
    await _cancel(previous);
    if (!_isViewCurrent(session, view)) {
      return;
    }
    try {
      final subscription = _service.watchConversations().listen(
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
    if (_disposed ||
        _activeUid == null ||
        !_state.canLoadMore ||
        cursor == null) {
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
      final result = await _service.listConversations(after: cursor);
      if (!_isPageCurrent(session, view, revision)) {
        return;
      }
      if (result.isFailure) {
        _paginationFailure(session, view, result.errorCode ?? 'unknown');
        return;
      }
      final page = result.data!;
      if (!_validPage(page)) {
        throw const FormatException('Invalid conversation membership.');
      }
      _history.append(page.conversations, page.nextCursor);
      _publishReady();
    } on FormatException {
      if (_isPageCurrent(session, view, revision)) {
        _paginationFailure(session, view, 'invalid-conversation-data');
      }
    } catch (_) {
      if (_isPageCurrent(session, view, revision)) {
        _paginationFailure(session, view, 'unknown');
      }
    }
  }

  @override
  Future<MessagingResult<Conversation>> getOrCreateConversation({
    required String sentryId,
  }) async {
    if (_disposed) {
      return MessagingResult<Conversation>.failure('session-changed');
    }
    final uid = _activeUid;
    if (uid == null) {
      return MessagingResult<Conversation>.failure('unauthenticated');
    }
    if (_initialization != null) {
      return MessagingResult<Conversation>.failure('operation-in-progress');
    }
    final session = _sessionGeneration;
    final token = Object();
    _initialization = token;
    notifyListeners();
    MessagingResult<Conversation> result;
    try {
      if (!_isSessionCurrent(session)) {
        return MessagingResult<Conversation>.failure('session-changed');
      }
      result = await _service.getOrCreateDirectConversation(sentryId: sentryId);
      if (_isSessionCurrent(session) &&
          result.isSuccess &&
          !result.data!.containsParticipant(uid)) {
        result = MessagingResult<Conversation>.failure(
          'invalid-conversation-data',
        );
      }
    } catch (_) {
      result = MessagingResult<Conversation>.failure('unknown');
    } finally {
      if (identical(_initialization, token)) {
        _initialization = null;
        if (!_disposed) {
          notifyListeners();
        }
      }
    }
    if (!_isSessionCurrent(session)) {
      return MessagingResult<Conversation>.failure('session-changed');
    }
    if (_isSessionFailure(result.errorCode)) {
      _failView(session, _viewGeneration, result.errorCode!);
      return MessagingResult<Conversation>.failure('session-changed');
    }
    return result;
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _sessionGeneration++;
    _activeUid = null;
    _initialization = null;
    unawaited(_cancel(_detachView()));
    _state = MessagingListState<Conversation>();
    super.dispose();
  }
}
