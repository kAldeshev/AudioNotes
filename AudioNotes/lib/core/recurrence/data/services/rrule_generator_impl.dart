import 'package:intl/intl.dart';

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
    switch (rule.frequency) {
      case RecurrenceFrequency.daily:
        return rule.interval == 1 ? 'Every day' : 'Every ${rule.interval} days';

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
      return interval == 1 ? 'Every week' : 'Every $interval weeks';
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
        return 'Every weekday';
      }
      if (days.length == 2 && days.toSet().containsAll(weekendFull)) {
        return 'Every weekend';
      }
      if (days.length == 1) {
        return 'Every ${days.first.fullLabel}';
      }
      return 'Every week on ${_joinDays(days)}';
    }

    if (days.length == 1) {
      return 'Every $interval weeks on ${days.first.fullLabel}';
    }
    return 'Every $interval weeks on ${_joinDays(days)}';
  }

  String _monthlyLabel(RecurrenceRule rule) {
    if (rule.bySetPos != null && rule.byWeekDays.isNotEmpty) {
      final posLabel = _positionLabel(rule.bySetPos!);
      final dayLabel = rule.byWeekDays.first.fullLabel;
      if (rule.interval == 1) {
        return 'Every $posLabel $dayLabel';
      }
      return 'Every ${rule.interval} months on $posLabel $dayLabel';
    }

    if (rule.byMonthDay != null) {
      final suffix = _ordinalSuffix(rule.byMonthDay!);
      if (rule.interval == 1) {
        return 'Monthly on the ${rule.byMonthDay}$suffix';
      }
      return 'Every ${rule.interval} months on the ${rule.byMonthDay}$suffix';
    }

    return rule.interval == 1 ? 'Every month' : 'Every ${rule.interval} months';
  }

  String _yearlyLabel(RecurrenceRule rule) {
    if (rule.byMonth != null && rule.byMonthDay != null) {
      final monthName =
          DateFormat('MMMM').format(DateTime(2000, rule.byMonth!));
      if (rule.interval == 1) {
        return 'Every year on $monthName ${rule.byMonthDay}';
      }
      return 'Every ${rule.interval} years on $monthName ${rule.byMonthDay}';
    }
    return rule.interval == 1 ? 'Every year' : 'Every ${rule.interval} years';
  }

  String _joinDays(List<RRuleWeekday> days) {
    if (days.length == 1) return days.first.fullLabel;
    final labels = days.map((d) => d.shortLabel).toList();
    return '${labels.sublist(0, labels.length - 1).join(', ')} & ${labels.last}';
  }

  String _positionLabel(int pos) => switch (pos) {
        1 => 'first',
        2 => 'second',
        3 => 'third',
        4 => 'fourth',
        5 => 'fifth',
        -1 => 'last',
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
