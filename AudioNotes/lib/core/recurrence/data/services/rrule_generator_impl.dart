import 'package:intl/intl.dart';

import '../../../l10n/l10n.dart';
import '../../domain/entities/recurrence_frequency.dart';
import '../../domain/entities/recurrence_rule.dart';
import '../../domain/entities/rrule_weekday.dart';
import '../../domain/services/rrule_generator.dart';

class RRuleGeneratorImpl implements RRuleGenerator {
  const RRuleGeneratorImpl();

  @override
  String generate(RecurrenceRule rule) {
    final parts = <String>['FREQ=${rule.frequency.rruleValue}'];

    if (rule.interval > 1) {
      parts.add('INTERVAL=${rule.interval}');
    }

    final byday = _buildByDay(rule);
    if (byday != null) parts.add('BYDAY=$byday');

    if (rule.byMonthDay != null && rule.bySetPos == null) {
      parts.add('BYMONTHDAY=${rule.byMonthDay}');
    }

    if (rule.byMonth != null && rule.frequency == RecurrenceFrequency.yearly) {
      parts.add('BYMONTH=${rule.byMonth}');
    }

    if (rule.until != null) {
      final utc = rule.until!.toUtc();
      final s = DateFormat("yyyyMMdd'T'HHmmss'Z'").format(utc);
      parts.add('UNTIL=$s');
    }

    if (rule.count != null) {
      parts.add('COUNT=${rule.count}');
    }

    if (rule.atHour != null) {
      parts
        ..add('BYHOUR=${rule.atHour}')
        ..add('BYMINUTE=${rule.atMinute ?? 0}');
    }
    if (rule.startDate != null) {
      parts.add('X-START=${DateFormat('yyyyMMdd').format(rule.startDate!)}');
    }

    return parts.join(';');
  }

  String? _buildByDay(RecurrenceRule rule) {
    switch (rule.frequency) {
      case RecurrenceFrequency.weekly:
        if (rule.byWeekDays.isEmpty) return null;
        return rule.byWeekDays.map((d) => d.rruleCode).join(',');

      case RecurrenceFrequency.monthly:
        if (rule.bySetPos != null && rule.byWeekDays.isNotEmpty) {
          final pos = rule.bySetPos!;
          final day = rule.byWeekDays.first.rruleCode;
          return '$pos$day';
        }
        return null;

      default:
        return null;
    }
  }

  @override
  String humanReadable(RecurrenceRule rule) {
    final n = rule.interval;
    switch (rule.frequency) {
      case RecurrenceFrequency.daily:
        return n == 1 ? tr('Every day') : tr('Every {0} days', {'0': n});

      case RecurrenceFrequency.weekly:
        return _weeklyLabel(rule);

      case RecurrenceFrequency.monthly:
        return _monthlyLabel(rule);

      case RecurrenceFrequency.yearly:
        return _yearlyLabel(rule);
    }
  }

  String _weeklyLabel(RecurrenceRule rule) {
    final days = rule.byWeekDays;
    final interval = rule.interval;

    if (days.isEmpty) {
      return interval == 1
          ? tr('Every week')
          : tr('Every {0} weeks', {'0': interval});
    }

    final weekdaysFull = {
      RRuleWeekday.monday,
      RRuleWeekday.tuesday,
      RRuleWeekday.wednesday,
      RRuleWeekday.thursday,
      RRuleWeekday.friday,
    };
    final weekendFull = {RRuleWeekday.saturday, RRuleWeekday.sunday};

    if (interval == 1) {
      if (days.length == 5 && days.toSet().containsAll(weekdaysFull)) {
        return tr('Every weekday');
      }
      if (days.length == 2 && days.toSet().containsAll(weekendFull)) {
        return tr('Every weekend');
      }
      if (days.length == 1) {
        return tr('Every {0}', {'0': days.first.fullLabel});
      }
      return tr('Every week on {0}', {'0': _joinDays(days)});
    }

    final on = days.length == 1 ? days.first.fullLabel : _joinDays(days);
    return tr('Every {0} weeks on {1}', {'0': interval, '1': on});
  }

  String _monthlyLabel(RecurrenceRule rule) {
    final n = rule.interval;
    if (rule.bySetPos != null && rule.byWeekDays.isNotEmpty) {
      final pos = _positionLabel(rule.bySetPos!);
      final day = rule.byWeekDays.first.fullLabel;
      if (n == 1) return tr('Every {0} {1}', {'0': pos, '1': day});
      return tr(
        'Every {0} months on {1} {2}',
        {'0': n, '1': pos, '2': day},
      );
    }

    final monthDay = rule.byMonthDay;
    if (monthDay != null) {
      final suffix = _ordinalSuffix(monthDay);
      if (n == 1) {
        return tr('Monthly on the {0}{1}', {'0': monthDay, '1': suffix});
      }
      return tr(
        'Every {0} months on the {1}{2}',
        {'0': n, '1': monthDay, '2': suffix},
      );
    }

    return n == 1 ? tr('Every month') : tr('Every {0} months', {'0': n});
  }

  String _yearlyLabel(RecurrenceRule rule) {
    final n = rule.interval;
    if (rule.byMonth != null && rule.byMonthDay != null) {
      // "January 5" / "5 января": the locale orders and inflects it.
      final date = DateFormat.MMMMd()
          .format(DateTime(2000, rule.byMonth!, rule.byMonthDay!));
      if (n == 1) return tr('Every year on {0}', {'0': date});
      return tr('Every {0} years on {1}', {'0': n, '1': date});
    }
    return n == 1 ? tr('Every year') : tr('Every {0} years', {'0': n});
  }

  String _joinDays(List<RRuleWeekday> days) {
    if (days.length == 1) return days.first.fullLabel;
    final labels = days.map((d) => d.shortLabel).toList();
    return tr('{0} & {1}', {
      '0': labels.sublist(0, labels.length - 1).join(', '),
      '1': labels.last,
    });
  }

  String _positionLabel(int pos) => switch (pos) {
        1 => tr('first'),
        2 => tr('second'),
        3 => tr('third'),
        4 => tr('fourth'),
        5 => tr('fifth'),
        -1 => tr('last'),
        _ => pos.toString(),
      };

  String _ordinalSuffix(int n) {
    if (n >= 11 && n <= 13) return 'th';
    return switch (n % 10) {
      1 => 'st',
      2 => 'nd',
      3 => 'rd',
      _ => 'th',
    };
  }
}
