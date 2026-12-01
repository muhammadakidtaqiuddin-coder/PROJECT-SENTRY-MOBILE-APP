class DateTimeUtils {
  DateTimeUtils._();

  static bool isSameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  // Example: 10:30 AM
  static String formatTime(DateTime dateTime) {
    final local = dateTime.toLocal();

    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;

    final minute = local.minute.toString().padLeft(2, '0');

    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  // Example: 01/12/2026
  static String formatDate(DateTime dateTime) {
    final local = dateTime.toLocal();

    final day = local.day.toString().padLeft(2, '0');

    final month = local.month.toString().padLeft(2, '0');

    return '$day/$month/${local.year}';
  }

  static String formatConversationTime(DateTime? dateTime, {DateTime? now}) {
    if (dateTime == null) {
      return '';
    }

    final current = (now ?? DateTime.now()).toLocal();
    final local = dateTime.toLocal();

    final yesterday = DateTime(current.year, current.month, current.day - 1);

    if (isSameDay(local, current)) {
      return formatTime(local);
    }

    if (isSameDay(local, yesterday)) {
      return 'Yesterday';
    }

    return formatDate(local);
  }

  static String formatDateSeparator(DateTime dateTime, {DateTime? now}) {
    final current = (now ?? DateTime.now()).toLocal();
    final local = dateTime.toLocal();

    final yesterday = DateTime(current.year, current.month, current.day - 1);

    if (isSameDay(local, current)) {
      return 'Today';
    }

    if (isSameDay(local, yesterday)) {
      return 'Yesterday';
    }

    return formatDate(local);
  }

  static String formatLastSeen(DateTime? lastSeen, {DateTime? now}) {
    if (lastSeen == null) {
      return 'Offline';
    }

    final current = (now ?? DateTime.now()).toLocal();
    final local = lastSeen.toLocal();

    final difference = current.difference(local);

    if (difference.isNegative) {
      return 'Offline';
    }

    if (difference.inMinutes < 1) {
      return 'Last seen just now';
    }

    if (difference.inMinutes < 60) {
      return 'Last seen ${difference.inMinutes}m ago';
    }

    if (isSameDay(current, local)) {
      return 'Last seen at ${formatTime(local)}';
    }

    return 'Last seen ${formatConversationTime(local, now: current)}';
  }
}
