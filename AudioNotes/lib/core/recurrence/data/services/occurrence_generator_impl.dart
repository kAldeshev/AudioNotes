import 'package:flutter/material.dart' show DateTimeRange;

import '../../../../features/tasks/domain/entities/task.dart';
import '../../domain/entities/recurrence_frequency.dart';
import '../../domain/entities/recurrence_rule.dart';
import '../../domain/entities/rrule_weekday.dart';
import '../../domain/services/occurrence_generator.dart';
import '../../domain/services/rrule_parser.dart';

class OccurrenceGeneratorImpl implements OccurrenceGenerator {
  const OccurrenceGeneratorImpl(this._parser);

  final RRuleParser _parser;

  @override
  List<DateTime> generate(Task task, DateTimeRange range) {
    if (!task.isRecurring || task.isOccurrence) return [];
    final rule = _parser.parse(task.rrule);
    if (rule == null) return [];

    final start = task.reminderAt ?? task.createdAt;
    final exceptions = _exceptionDates(task);
    final results = <DateTime>[];
    _iterate(rule, start, range, exceptions, results);
    return results;
  }

  @override
  DateTime? next(Task task, {DateTime? after}) {
    if (!task.isRecurring || task.isOccurrence) return null;
    final rule = _parser.parse(task.rrule);
    if (rule == null) return null;

    final base = after ?? DateTime.now();
    final end = base.add(const Duration(days: 730));
    final start = task.reminderAt ?? task.createdAt;
    final exceptions = _exceptionDates(task);
    final results = <DateTime>[];
    _iterate(
        rule, start, DateTimeRange(start: base, end: end), exceptions, results);
    return results.isEmpty ? null : results.first;
  }

  // ─── Core iteration ──────────────────────────────────────────────────────────

  void _iterate(
    RecurrenceRule rule,
    DateTime seriesStart,
    DateTimeRange range,
    Set<String> exceptions,
    List<DateTime> out,
  ) {
    switch (rule.frequency) {
      case RecurrenceFrequency.daily:
        _iterateDaily(rule, seriesStart, range, exceptions, out);
      case RecurrenceFrequency.weekly:
        _iterateWeekly(rule, seriesStart, range, exceptions, out);
      case RecurrenceFrequency.monthly:
        _iterateMonthly(rule, seriesStart, range, exceptions, out);
      case RecurrenceFrequency.yearly:
        _iterateYearly(rule, seriesStart, range, exceptions, out);
    }
  }

  void _iterateDaily(
    RecurrenceRule rule,
    DateTime start,
    DateTimeRange range,
    Set<String> exceptions,
    List<DateTime> out,
  ) {
    var cursor = _atTime(start, start);
    int count = 0;
    while (!cursor.isAfter(range.end)) {
      if (_checkCount(rule, count)) break;
      if (_checkUntil(rule, cursor)) break;
      if (!cursor.isBefore(range.start) && !_isException(cursor, exceptions)) {
        out.add(cursor);
        count++;
      }
      cursor = cursor.add(Duration(days: rule.interval));
    }
  }

  void _iterateWeekly(
    RecurrenceRule rule,
    DateTime start,
    DateTimeRange range,
    Set<String> exceptions,
    List<DateTime> out,
  ) {
    final targetDays = rule.byWeekDays.isEmpty
        ? [RRuleWeekday.fromDartWeekday(start.weekday)]
        : ([...rule.byWeekDays]..sort((a, b) => a.index.compareTo(b.index)));

    // Find the Monday of the week containing seriesStart
    final startMonday = start.subtract(Duration(days: start.weekday - 1));
    var weekMonday = _toDate(startMonday);
    int count = 0;

    while (true) {
      for (final day in targetDays) {
        final candidate =
            weekMonday.add(Duration(days: day.index)); // index 0=Mo … 6=Su
        final occurrence = _atTime(candidate, start);
        if (occurrence.isAfter(range.end)) return;
        if (_checkCount(rule, count)) return;
        if (_checkUntil(rule, occurrence)) return;
        if (!occurrence.isBefore(range.start) &&
            !occurrence.isBefore(start) &&
            !_isException(occurrence, exceptions)) {
          out.add(occurrence);
          count++;
        }
      }
      weekMonday = weekMonday.add(Duration(days: 7 * rule.interval));
    }
  }

  void _iterateMonthly(
    RecurrenceRule rule,
    DateTime start,
    DateTimeRange range,
    Set<String> exceptions,
    List<DateTime> out,
  ) {
    var year = start.year;
    var month = start.month;
    int count = 0;

    while (true) {
      DateTime? candidate;

      if (rule.bySetPos != null && rule.byWeekDays.isNotEmpty) {
        candidate = _nthWeekdayOfMonth(
            year, month, rule.byWeekDays.first, rule.bySetPos!);
      } else {
        final day = rule.byMonthDay ?? start.day;
        final daysInMonth = DateTime(year, month + 1, 0).day;
        if (day <= daysInMonth) {
          candidate = DateTime(year, month, day);
        }
      }

      if (candidate != null) {
        final occurrence = _atTime(candidate, start);
        if (occurrence.isAfter(range.end)) return;
        if (_checkCount(rule, count)) return;
        if (_checkUntil(rule, occurrence)) return;
        if (!occurrence.isBefore(range.start) &&
            !occurrence.isBefore(start) &&
            !_isException(occurrence, exceptions)) {
          out.add(occurrence);
          count++;
        }
      }

      month += rule.interval;
      while (month > 12) {
        month -= 12;
        year++;
      }
      if (year > range.end.year + 10) return; // safety valve
    }
  }

  void _iterateYearly(
    RecurrenceRule rule,
    DateTime start,
    DateTimeRange range,
    Set<String> exceptions,
    List<DateTime> out,
  ) {
    final targetMonth = rule.byMonth ?? start.month;
    final targetDay = rule.byMonthDay ?? start.day;
    var year = start.year;
    int count = 0;

    while (true) {
      final daysInMonth = DateTime(year, targetMonth + 1, 0).day;
      if (targetDay <= daysInMonth) {
        final candidate = DateTime(year, targetMonth, targetDay);
        final occurrence = _atTime(candidate, start);
        if (occurrence.isAfter(range.end)) return;
        if (_checkCount(rule, count)) return;
        if (_checkUntil(rule, occurrence)) return;
        if (!occurrence.isBefore(range.start) &&
            !occurrence.isBefore(start) &&
            !_isException(occurrence, exceptions)) {
          out.add(occurrence);
          count++;
        }
      }
      year += rule.interval;
      if (year > range.end.year + 10) return;
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────────

  /// Returns the Nth weekday of [month] in [year].
  /// pos > 0: 1st, 2nd … pos < 0: -1 = last, etc.
  DateTime? _nthWeekdayOfMonth(
      int year, int month, RRuleWeekday weekday, int pos) {
    final dartWeekday = weekday.index + 1; // 1=Mo … 7=Su
    final daysInMonth = DateTime(year, month + 1, 0).day;

    if (pos > 0) {
      // Find first occurrence of weekday, then add (pos-1)*7 days
      var day = 1;
      while (DateTime(year, month, day).weekday != dartWeekday) {
        day++;
        if (day > 7) return null;
      }
      final result = day + (pos - 1) * 7;
      if (result > daysInMonth) return null;
      return DateTime(year, month, result);
    } else {
      // pos == -1: find last occurrence
      var day = daysInMonth;
      while (DateTime(year, month, day).weekday != dartWeekday) {
        day--;
        if (day < 1) return null;
      }
      // pos == -2 would be second-to-last, etc.
      final offset = (-pos - 1) * 7;
      final result = day - offset;
      if (result < 1) return null;
      return DateTime(year, month, result);
    }
  }

  /// Attaches [timeSource]'s time-of-day to [date]'s date.
  DateTime _atTime(DateTime date, DateTime timeSource) => DateTime(
        date.year,
        date.month,
        date.day,
        timeSource.hour,
        timeSource.minute,
        timeSource.second,
      );

  /// Strips time so we get just a date for comparison.
  DateTime _toDate(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _checkCount(RecurrenceRule rule, int count) =>
      rule.count != null && count >= rule.count!;

  bool _checkUntil(RecurrenceRule rule, DateTime d) =>
      rule.until != null && d.isAfter(rule.until!);

  Set<String> _exceptionDates(Task task) =>
      task.recurrenceExceptions.map(_dateKey).toSet();

  bool _isException(DateTime d, Set<String> exceptions) =>
      exceptions.contains(_dateKey(d));

  String _dateKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
}
