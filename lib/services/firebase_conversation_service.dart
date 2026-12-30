import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/conversation.dart';
import '../models/messaging_result.dart';
import 'conversation_initializer.dart';
import 'conversation_reader.dart';
import 'conversation_service.dart';

/// Concrete Firebase-backed conversation service.
///
/// Composes the initialization and retrieval components
/// while maintaining a shared authentication lifecycle.
///
/// Firestore security rules remain authoritative.
final class FirebaseConversationService implements ConversationService {
  // ==========================================
  // FIREBASE CONSTRUCTION
  // ==========================================

  factory FirebaseConversationService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) {
    final firebaseFirestore = firestore ?? FirebaseFirestore.instance;

    final firebaseAuth = auth ?? FirebaseAuth.instance;

    return FirebaseConversationService.withGateways(
      initializationGateway: FirebaseConversationInitializationGateway(
        firebaseFirestore,
      ),
      readGateway: FirebaseConversationReadGateway(firebaseFirestore),
      currentUid: () => firebaseAuth.currentUser?.uid,
      authChanges: firebaseAuth.authStateChanges().map((user) => user?.uid),
    );
  }

  // ==========================================
  // INJECTABLE CONSTRUCTION
  // ==========================================

  /// Constructs the service using injectable persistence
  /// and authentication dependencies.
  ///
  /// The authentication source is subscribed to once.
  /// Its events are distributed to the composed components.
  FirebaseConversationService.withGateways({
    required ConversationInitializationGateway initializationGateway,
    required ConversationReadGateway readGateway,
    required this._currentUid,
    required Stream<String?> authChanges,
  }) {
    _observedUid = _currentUid();

    _initializer = ConversationInitializer(
      gateway: initializationGateway,
      currentUid: _effectiveUid,
      authChanges: () => _sessionEvents.stream,
    );

    _reader = ConversationReader(
      gateway: readGateway,
      currentUid: _effectiveUid,
      authChanges: _sessionEvents.stream,
    );

    _authSubscription = authChanges.listen(
      _handleAuthChange,
      onError: (Object error, StackTrace stack) {
        _invalidateAuth();
      },
      onDone: _invalidateAuth,
    );
  }

  // ==========================================
  // SERVICE DEPENDENCIES
  // ==========================================

  final String? Function() _currentUid;

  late final ConversationInitializer _initializer;

  late final ConversationReader _reader;

  late final StreamSubscription<String?> _authSubscription;

  /// Internal authentication event distribution.
  final _sessionEvents = StreamController<String?>.broadcast(sync: true);

  // ==========================================
  // SERVICE LIFECYCLE STATE
  // ==========================================

  String? _observedUid;

  int _generation = 0;

  bool _authFailed = false;

  bool _closed = false;

  Future<void>? _closeFuture;

  /// Indicates whether this service has been closed.
  bool get isClosed => _closed;

  // ==========================================
  // AUTHENTICATION STATE
  // ==========================================

  /// Prevents the composed components from initiating
  /// operations after disposal or authentication failure.
  String? _effectiveUid() {
    if (_closed || _authFailed) {
      return null;
    }

    return _currentUid();
  }

  void _observeUid(String? uid) {
    if (_observedUid != uid) {
      _observedUid = uid;

      _generation++;
    }
  }

  void _handleAuthChange(String? uid) {
    if (_closed || _authFailed) {
      return;
    }

    _observeUid(uid);

    _sessionEvents.add(uid);
  }

  /// Authentication observation failure permanently
  /// invalidates this service instance.
  void _invalidateAuth() {
    if (_closed || _authFailed) {
      return;
    }

    _authFailed = true;

    _generation++;

    _sessionEvents.addError(StateError('Authentication observation failed.'));
  }

  // ==========================================
  // SESSION VALIDATION
  // ==========================================

  bool _isCurrent({required String uid, required int generation}) {
    if (_closed || _authFailed) {
      return false;
    }

    final actualUid = _currentUid();

    _observeUid(actualUid);

    return actualUid == uid && _generation == generation;
  }

  // ==========================================
  // GUARDED SERVICE OPERATIONS
  // ==========================================

  /// Adds a service-level session check around the
  /// composed component's own operation protection.
  ///
  /// Successful results belonging to an invalidated
  /// authentication generation must not be returned.
  Future<MessagingResult<T>> _perform<T extends Object>(
    Future<MessagingResult<T>> Function() operation,
  ) async {
    if (_closed || _authFailed) {
      return MessagingResult<T>.failure('session-changed');
    }

    final uid = _currentUid();

    _observeUid(uid);

    if (uid == null) {
      return MessagingResult<T>.failure('unauthenticated');
    }

    final generation = _generation;

    try {
      final result = await operation();

      if (!_isCurrent(uid: uid, generation: generation)) {
        return MessagingResult<T>.failure('session-changed');
      }

      return result;
    } catch (_) {
      if (!_isCurrent(uid: uid, generation: generation)) {
        return MessagingResult<T>.failure('session-changed');
      }

      return MessagingResult<T>.failure('unknown');
    }
  }

  // ==========================================
  // CONVERSATION INITIALIZATION
  // ==========================================

  @override
  Future<MessagingResult<Conversation>> getOrCreateDirectConversation({
    required String sentryId,
  }) {
    return _perform<Conversation>(
      () => _initializer.getOrCreateDirectConversation(sentryId: sentryId),
    );
  }

  // ==========================================
  // DIRECT CONVERSATION RETRIEVAL
  // ==========================================

  @override
  Future<MessagingResult<Conversation>> getConversation({
    required String conversationId,
  }) {
    return _perform<Conversation>(
      () => _reader.getConversation(conversationId: conversationId),
    );
  }

  // ==========================================
  // PAGINATED CONVERSATION RETRIEVAL
  // ==========================================

  @override
  Future<MessagingResult<ConversationPage>> listConversations({
    ConversationCursor? after,
  }) {
    return _perform<ConversationPage>(
      () => _reader.listConversations(after: after),
    );
  }

  // ==========================================
  // REAL-TIME CONVERSATION OBSERVATION
  // ==========================================

  @override
  Stream<MessagingResult<ConversationPage>> watchConversations() {
    if (_closed || _authFailed) {
      return Stream.value(
        MessagingResult<ConversationPage>.failure('session-changed'),
      );
    }

    // The reader binds each observation to the session
    // active at subscription time.
    return _reader.watchConversations();
  }

  // ==========================================
  // SERVICE DISPOSAL
  // ==========================================

  /// Closes the service and invalidates outstanding
  /// operations and active observations.
  ///
  /// Closing the service cannot undo an acknowledged
  /// backend mutation.
  ///
  /// Repeated calls share the same disposal future.
  Future<void> close() {
    return _closeFuture ??= _shutdown();
  }

  Future<void> _shutdown() async {
    _closed = true;

    _generation++;

    try {
      await _reader.close();
    } finally {
      try {
        await _authSubscription.cancel();
      } finally {
        await _sessionEvents.close();
      }
    }
  }
}
