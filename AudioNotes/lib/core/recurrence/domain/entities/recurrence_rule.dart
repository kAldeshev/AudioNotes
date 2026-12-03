import 'package:equatable/equatable.dart';

import 'recurrence_frequency.dart';
import 'rrule_weekday.dart';

class RecurrenceRule extends Equatable {
  const RecurrenceRule({
    required this.frequency,
    this.interval = 1,
    this.byWeekDays = const [],
    this.byMonthDay,
    this.bySetPos,
    this.byMonth,
    this.until,
    this.count,
    this.startDate,
    this.atHour,
    this.atMinute,
  });

  final RecurrenceFrequency frequency;

  // INTERVAL=N — how many units between occurrences (default 1)
  final int interval;

  // BYDAY weekdays — for WEEKLY: the selected days; for MONTHLY+bySetPos: the target weekday
  final List<RRuleWeekday> byWeekDays;

  // BYMONTHDAY=N — day-of-month for MONTHLY (when bySetPos is null) and YEARLY
  final int? byMonthDay;

  // Position for nth-weekday monthly: -1=last, 1=first, 2=second, 3=third, 4=fourth, 5=fifth
  final int? bySetPos;

  // BYMONTH=N — month number for YEARLY
  final int? byMonth;

  // UNTIL — end date (inclusive)
  final DateTime? until;

  // COUNT — total number of occurrences
  final int? count;

  // First day of the series (X-START, app only)
  final DateTime? startDate;

  // Time of day when the next task is created (BYHOUR / BYMINUTE, app only)
  final int? atHour;
  final int? atMinute;

  RecurrenceRule copyWith({
    RecurrenceFrequency? frequency,
    int? interval,
    List<RRuleWeekday>? byWeekDays,
    Object? byMonthDay = _keep,
    Object? bySetPos = _keep,
    Object? byMonth = _keep,
    Object? until = _keep,
    Object? count = _keep,
    Object? startDate = _keep,
  }) {
    return RecurrenceRule(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      byWeekDays: byWeekDays ?? this.byWeekDays,
      byMonthDay: byMonthDay == _keep ? this.byMonthDay : byMonthDay as int?,
      bySetPos: bySetPos == _keep ? this.bySetPos : bySetPos as int?,
      byMonth: byMonth == _keep ? this.byMonth : byMonth as int?,
      until: until == _keep ? this.until : until as DateTime?,
      count: count == _keep ? this.count : count as int?,
      startDate: startDate == _keep ? this.startDate : startDate as DateTime?,
      atHour: atHour,
      atMinute: atMinute,
    );
  }

  static const Object _keep = Object();

  @override
  List<Object?> get props => [
        frequency,
        interval,
        byWeekDays,
        byMonthDay,
        bySetPos,
        byMonth,
        until,
        count,
        startDate,
        atHour,
        atMinute,
      ];
}
