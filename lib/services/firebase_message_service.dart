import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/message.dart';
import '../models/messaging_result.dart';
import 'message_reader.dart';
import 'message_sender.dart';
import 'message_service.dart';

/// Identifies an in-flight logical send within
/// one authentication generation.
typedef _SendKey = ({int generation, String conversationId, String messageId});

/// Concrete Firebase-backed message service.
///
/// Composes message sending, retrieval, pagination
/// and observation under one authentication lifecycle.
///
/// Firestore security rules remain authoritative.
final class FirebaseMessageService implements MessageService {
  // ==========================================
  // FIREBASE CONSTRUCTION
  // ==========================================

  factory FirebaseMessageService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) {
    final firebaseFirestore = firestore ?? FirebaseFirestore.instance;

    final firebaseAuth = auth ?? FirebaseAuth.instance;

    return FirebaseMessageService.withGateways(
      sendGateway: FirebaseMessageSendGateway(firebaseFirestore),
      readGateway: FirebaseMessageReadGateway(firebaseFirestore),
      currentUid: () => firebaseAuth.currentUser?.uid,
      authChanges: firebaseAuth.authStateChanges().map((user) => user?.uid),
    );
  }

  // ==========================================
  // INJECTABLE CONSTRUCTION
  // ==========================================

  FirebaseMessageService.withGateways({
    required MessageSendGateway sendGateway,
    required MessageReadGateway readGateway,
    required this._currentUid,
    required Stream<String?> authChanges,
  }) {
    _observedUid = _currentUid();

    _sender = MessageSender(
      gateway: sendGateway,
      currentUid: _effectiveUid,
      authChanges: () => _sessionEvents.stream,
    );

    _reader = MessageReader(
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

  late final MessageSender _sender;

  late final MessageReader _reader;

  late final StreamSubscription<String?> _authSubscription;

  final _sessionEvents = StreamController<String?>.broadcast(sync: true);

  /// Prevents simultaneous local sends using the
  /// same conversation and message identifiers.
  final _inFlightSends = <_SendKey>{};

  // ==========================================
  // SERVICE LIFECYCLE
  // ==========================================

  String? _observedUid;

  int _generation = 0;

  bool _authFailed = false;

  bool _closed = false;

  Future<void>? _closeFuture;

  bool get isClosed => _closed;

  // ==========================================
  // AUTHENTICATION STATE
  // ==========================================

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

  /// Authentication observation errors permanently
  /// invalidate the service instance.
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

  Future<MessagingResult<T>> _perform<T extends Object>(
    Future<MessagingResult<T>> Function(int generation) operation,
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
      final result = await operation(generation);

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
  // AUTHENTICATED MESSAGE SENDING
  // ==========================================

  @override
  Future<MessagingResult<Message>> sendTextMessage({
    required String conversationId,
    required String messageId,
    required String text,
  }) {
    return _perform<Message>((generation) async {
      final key = (
        generation: generation,
        conversationId: conversationId,
        messageId: messageId,
      );

      // A second simultaneous request for the same
      // logical message must not submit another write.
      if (!_inFlightSends.add(key)) {
        return MessagingResult<Message>.failure('operation-in-progress');
      }

      try {
        return await _sender.sendTextMessage(
          conversationId: conversationId,
          messageId: messageId,
          text: text,
        );
      } finally {
        _inFlightSends.remove(key);
      }
    });
  }

  // ==========================================
  // DIRECT MESSAGE RETRIEVAL
  // ==========================================

  @override
  Future<MessagingResult<Message>> getMessage({
    required String conversationId,
    required String messageId,
  }) {
    return _perform<Message>(
      (_) => _reader.getMessage(
        conversationId: conversationId,
        messageId: messageId,
      ),
    );
  }

  // ==========================================
  // PAGINATED MESSAGE HISTORY
  // ==========================================

  @override
  Future<MessagingResult<MessagePage>> listMessages({
    required String conversationId,
    MessageCursor? after,
  }) {
    return _perform<MessagePage>(
      (_) => _reader.listMessages(conversationId: conversationId, after: after),
    );
  }

  // ==========================================
  // REAL-TIME MESSAGE OBSERVATION
  // ==========================================

  @override
  Stream<MessagingResult<MessagePage>> watchMessages({
    required String conversationId,
  }) {
    if (_closed || _authFailed) {
      return Stream.value(
        MessagingResult<MessagePage>.failure('session-changed'),
      );
    }

    // The reader binds each observation to the
    // authentication session active at subscription.
    return _reader.watchMessages(conversationId: conversationId);
  }

  // ==========================================
  // RESOURCE DISPOSAL
  // ==========================================

  /// Invalidates active observations and outstanding
  /// operations without undoing committed writes.
  ///
  /// Repeated calls share the same disposal future.
  Future<void> close() {
    return _closeFuture ??= _shutdown();
  }

  Future<void> _shutdown() async {
    _closed = true;

    _generation++;

    _inFlightSends.clear();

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
