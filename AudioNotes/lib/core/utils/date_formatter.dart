import 'package:intl/intl.dart';

abstract class DateFormatter {
  static final _timeFormat = DateFormat('h:mm a');
  static final _todayFormat = DateFormat('h:mm a');
  static final _thisWeekFormat = DateFormat('EEE, h:mm a');
  static final _fullFormat = DateFormat('MMM d, yyyy');

  static String format(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateDay = DateTime(date.year, date.month, date.day);
    final difference = today.difference(dateDay).inDays;

    if (difference == 0) return 'Today ${_todayFormat.format(date)}';
    if (difference == 1) return 'Yesterday ${_todayFormat.format(date)}';
    if (difference < 7) return _thisWeekFormat.format(date);
    return _fullFormat.format(date);
  }

  static String formatDueDate(DateTime dueDate) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final diff = dueDay.difference(today).inDays;

    final hasTime = dueDate.hour != 0 || dueDate.minute != 0;
    final timeStr = hasTime ? ' at ${_timeFormat.format(dueDate)}' : '';

    if (diff == 0) return 'Today$timeStr';
    if (diff == 1) return 'Tomorrow$timeStr';
    if (diff == -1) return 'Yesterday$timeStr';

    final yearSuffix = dueDate.year != now.year ? ', ${dueDate.year}' : '';
    return '${DateFormat('MMM d').format(dueDate)}$yearSuffix$timeStr';
  }
}
