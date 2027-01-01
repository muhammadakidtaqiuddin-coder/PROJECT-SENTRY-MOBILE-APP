import 'package:flutter/foundation.dart';

/// Tracks the contiguous portion of the confirmed history of one view.
///
/// Immutable messages can retain a verified overlapping tail. Mutable
/// conversations must be re-read from a changed live window. Disconnected
/// history is not displayed as contiguous; its old boundary is retained as
/// a recovery target until pagination reaches it or exhausts the query.
final class MessagingHistory<T extends Object, C extends Object> {
  MessagingHistory({
    required this.idOf,
    required this.compare,
    required this.immutableRecords,
  });

  final String Function(T) idOf;
  final int Function(T, T) compare;
  final bool immutableRecords;

  List<T> _items = [];
  List<T>? _head;
  C? _cursor;
  T? _recoveryBoundary;

  List<T> get items => List<T>.unmodifiable(_items);
  C? get nextCursor => _cursor;
  bool get hasHistoryGap => _recoveryBoundary != null;

  void clear() {
    _items = [];
    _head = null;
    _cursor = null;
    _recoveryBoundary = null;
  }

  void _validate(List<T> records) {
    final ids = <String>{};
    for (var i = 0; i < records.length; i++) {
      if (!ids.add(idOf(records[i])) ||
          (i > 0 && compare(records[i - 1], records[i]) >= 0)) {
        throw const FormatException('Invalid history ordering or identity.');
      }
    }
  }

  void _validateImmutableMatches(List<T> records) {
    if (!immutableRecords) {
      return;
    }
    final known = {for (final item in _items) idOf(item): item};
    for (final item in records) {
      final prior = known[idOf(item)];
      if (prior != null && prior != item) {
        throw const FormatException('Confirmed immutable record changed.');
      }
    }
  }

  /// Returns false for identical live snapshots, leaving pagination intact.
  /// All validation occurs before state is changed.
  bool replaceHead(List<T> records, C? cursor) {
    _validate(records);
    _validateImmutableMatches(records);
    if (records.isEmpty && cursor != null) {
      throw const FormatException('Empty page cannot have a cursor.');
    }
    if (listEquals(_head, records)) {
      return false;
    }

    final previous = _items;
    final previousCursor = _cursor;
    var target = _recoveryBoundary;
    if (previous.isNotEmpty &&
        (target == null || compare(previous.last, target) > 0)) {
      target = previous.last;
    }

    var merged = List<T>.of(records);
    var next = cursor;

    if (immutableRecords &&
        cursor != null &&
        previous.isNotEmpty &&
        records.isNotEmpty &&
        compare(records.first, previous.first) <= 0) {
      // Retain an older tail only if the new window ends on a known,
      // unchanged record and contains all previously known records inside
      // that window. A backward/reset snapshot is conservatively rebased.
      final boundary = previous.indexWhere(
        (item) => idOf(item) == idOf(records.last),
      );
      final headIds = records.map(idOf).toSet();
      final completeOverlap = previous.every(
        (item) =>
            compare(item, records.first) < 0 ||
            compare(item, records.last) > 0 ||
            headIds.contains(idOf(item)),
      );
      if (boundary >= 0 && completeOverlap) {
        final tail = previous.skip(boundary + 1).toList();
        merged = [...records, ...tail];
        // If the old boundary is exactly the new boundary and old history
        // was exhausted, that exhaustion is still known.
        next = previousCursor;
      }
    }

    _head = List<T>.of(records);
    _items = merged;
    _cursor = next;
    _recoveryBoundary = target;
    _resolveGapIfReached();
    return true;
  }

  /// Appends only a strictly older, nonoverlapping confirmed page.
  void append(List<T> records, C? cursor) {
    if (_cursor == null || _items.isEmpty) {
      throw const FormatException('No history continuation is available.');
    }
    _validate(records);
    if (records.isEmpty && cursor != null) {
      throw const FormatException('Empty page cannot have a cursor.');
    }
    final ids = _items.map(idOf).toSet();
    if (records.any((item) => ids.contains(idOf(item))) ||
        (records.isNotEmpty && compare(_items.last, records.first) >= 0)) {
      throw const FormatException('Invalid history continuation boundary.');
    }
    _items = [..._items, ...records];
    _cursor = cursor;
    _resolveGapIfReached();
  }

  void _resolveGapIfReached() {
    final target = _recoveryBoundary;
    if (_cursor == null ||
        target == null ||
        (_items.isNotEmpty && compare(_items.last, target) >= 0)) {
      _recoveryBoundary = null;
    }
  }
}
