import 'package:intl/intl.dart';

import '../l10n/l10n.dart';

/// Dates in the language of the interface. Formats are made on each call,
/// so they follow a language change.
abstract class DateFormatter {
  static String _time(DateTime d) => DateFormat.jm().format(d);

  static String format(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateDay = DateTime(date.year, date.month, date.day);
    final difference = today.difference(dateDay).inDays;

    if (difference == 0) return tr('Today {0}', {'0': _time(date)});
    if (difference == 1) return tr('Yesterday {0}', {'0': _time(date)});
    if (difference < 7) return DateFormat.E().add_jm().format(date);
    return DateFormat.yMMMd().format(date);
  }

  static String formatDueDate(DateTime dueDate) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final diff = dueDay.difference(today).inDays;

    final hasTime = dueDate.hour != 0 || dueDate.minute != 0;
    final timeStr = hasTime ? tr(' at {0}', {'0': _time(dueDate)}) : '';

    if (diff == 0) return '${tr('Today')}$timeStr';
    if (diff == 1) return '${tr('Tomorrow')}$timeStr';
    if (diff == -1) return '${tr('Yesterday')}$timeStr';

    final day = dueDate.year != now.year
        ? DateFormat.yMMMd().format(dueDate)
        : DateFormat.MMMd().format(dueDate);
    return '$day$timeStr';
  }
}
