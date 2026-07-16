import 'package:intl/intl.dart';

abstract class DateFormatter {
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
}
