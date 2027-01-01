import '../core/utils/messaging_error_mapper.dart';

/// Loading lifecycle of a messaging collection.
enum MessagingLoadStatus { idle, loading, ready, failed }

/// Immutable reactive state for a collection of confirmed
/// conversations or messages.
///
/// Unlike a service page, this state may contain records
/// merged from multiple confirmed pages.
final class MessagingListState<T extends Object> {
  MessagingListState({
    this.status = MessagingLoadStatus.idle,
    Iterable<T> items = const [],
    this.isLoadingMore = false,
    this.mayHaveMore = false,
    this.hasHistoryGap = false,
    this.errorCode,
  }) : items = List<T>.unmodifiable(items) {
    final code = errorCode;

    if (code != null && code.trim().isEmpty) {
      throw ArgumentError('Invalid messaging error code.');
    }

    if (status != MessagingLoadStatus.ready) {
      if (this.items.isNotEmpty ||
          isLoadingMore ||
          mayHaveMore ||
          hasHistoryGap) {
        throw ArgumentError(
          'Inactive messaging state cannot retain records '
          'or pagination information.',
        );
      }
    }

    if (status == MessagingLoadStatus.failed && code == null) {
      throw ArgumentError('Failed messaging state requires an error code.');
    }

    if ((status == MessagingLoadStatus.idle ||
            status == MessagingLoadStatus.loading) &&
        code != null) {
      throw ArgumentError('Idle and loading states cannot contain errors.');
    }

    if (isLoadingMore && !mayHaveMore && !hasHistoryGap) {
      throw ArgumentError(
        'Pagination requires available history '
        'or an unresolved history gap.',
      );
    }
  }

  final MessagingLoadStatus status;

  /// Immutable confirmed records.
  final List<T> items;

  /// Whether an additional history request is active.
  final bool isLoadingMore;

  /// Whether an older continuation may be available.
  final bool mayHaveMore;

  /// Indicates that continuity between loaded records
  /// has not yet been established.
  ///
  /// Controllers must not silently represent a collection
  /// containing an unresolved gap as complete history.
  final bool hasHistoryGap;

  /// Controlled service or controller error code.
  ///
  /// A ready state may retain confirmed records following
  /// a recoverable pagination or refresh failure.
  final String? errorCode;

  bool get isIdle => status == MessagingLoadStatus.idle;

  bool get isLoading => status == MessagingLoadStatus.loading;

  bool get isReady => status == MessagingLoadStatus.ready;

  bool get isFailed => status == MessagingLoadStatus.failed;

  bool get isEmpty => isReady && items.isEmpty;

  bool get hasData => items.isNotEmpty;

  bool get hasError => errorCode != null;

  bool get canLoadMore =>
      isReady && !isLoadingMore && (mayHaveMore || hasHistoryGap);

  String? get errorMessage {
    final code = errorCode;

    return code == null ? null : MessagingErrorMapper.getMessage(code);
  }
}
