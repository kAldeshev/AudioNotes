import 'package:flutter/material.dart' show DateTimeRange;

import '../../../../features/tasks/domain/entities/subtask.dart';
import '../../../../features/tasks/domain/entities/task.dart';
import '../entities/recurrence_rule.dart';
import 'occurrence_generator.dart';
import 'rrule_generator.dart';
import 'rrule_parser.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

// Local days can last 23 hours, which breaks counting them.
DateTime _utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Creates recurring tasks on schedule, like Notion repeating templates: a new
/// task appears on its day even when the previous one is still open.
///
/// The series keeps its id (calendar events and reminders point to it) and
/// becomes the newest instance; earlier instances are split off as copies.
class RecurringTaskPlanner {
  const RecurringTaskPlanner(this._parser, this._generator, this._occurrences);

  /// Protects from flooding the list after a very long break.
  static const maxCatchUp = 30;

  final RRuleParser _parser;
  final RRuleGenerator _generator;
  final OccurrenceGenerator _occurrences;

  /// Prepares a task whose rule was just set or changed.
  Task start(Task task, DateTime now) {
    final rule = _parser.parse(task.rrule);
    if (rule == null) return task.copyWith(recurrenceAt: null);
    var result = task;
    final first = rule.startDate;
    if (first != null) result = result.copyWith(dueDate: _dueOn(task, first));
    final anchor = _day(first ?? result.dueDate ?? result.reminderAt ?? now);
    final today = _day(now);
    return result.copyWith(
      recurrenceAt: anchor.isBefore(today) ? today : anchor,
    );
  }

  /// Days on which the next instances should already exist at [now].
  List<DateTime> dueDays(Task task, DateTime now) {
    final rule = _parser.parse(task.rrule);
    final anchor = task.recurrenceAt;
    if (!task.isRecurring || task.isOccurrence) return const [];
    if (rule == null || anchor == null || !anchor.isBefore(now)) {
      return const [];
    }
    final from = DateTime(anchor.year, anchor.month, anchor.day,
        rule.atHour ?? 0, rule.atMinute ?? 0);
    if (from.isAfter(now)) return const [];

    final probe = task.copyWith(
      reminderAt: from,
      rrule: _generator.generate(rule.copyWith(
        until: null,
        count: null,
        startDate: null,
      )),
    );
    var days = _occurrences
        .generate(probe, DateTimeRange(start: from, end: now))
        .where((t) => !t.isAfter(now))
        .map(_day)
        .where((d) =>
            d.isAfter(_day(anchor)) &&
            (rule.until == null || !d.isAfter(_day(rule.until!))))
        .toList();
    if (rule.count != null) days = days.take(rule.count! - 1).toList();
    return days.length <= maxCatchUp
        ? days
        : days.sublist(days.length - maxCatchUp);
  }

  /// Splits [series] into the finished instance and the next one on [day].
  ({Task previous, Task next}) advance(
    Task series,
    DateTime day,
    DateTime now,
    String Function() newId,
  ) {
    final rule = _parser.parse(series.rrule)!;
    final previous = Task(
      id: newId(),
      title: series.title,
      isCompleted: series.isCompleted,
      completedAt: series.completedAt,
      createdAt: series.createdAt,
      dueDate: series.dueDate,
      priority: series.priority,
      subtasks: series.subtasks,
      category: series.category,
      projectId: series.projectId,
      lastModified: series.lastModified,
      description: series.description,
      status: series.status,
      assigneeIds: series.assigneeIds,
    );
    final anchor = series.recurrenceAt!;
    final shift = _utc(day).difference(_utc(anchor)).inDays;
    final reminder = series.reminderAt;
    final next = series.copyWith(
      isCompleted: false,
      completedAt: null,
      status: null,
      createdAt: now,
      lastModified: now,
      dueDate: _dueOn(series, day),
      reminderAt: reminder == null
          ? null
          : DateTime(reminder.year, reminder.month, reminder.day + shift,
              reminder.hour, reminder.minute),
      subtasks: series.subtasks
          .map((s) => Subtask(id: newId(), title: s.title))
          .toList(),
      recurrenceAt: day,
      rrule: _generator.generate(_consume(rule)),
    );
    return (previous: previous, next: next);
  }

  RecurrenceRule _consume(RecurrenceRule rule) => rule.copyWith(
        count: rule.count == null ? null : rule.count! - 1,
        startDate: null,
      );

  DateTime _dueOn(Task task, DateTime day) => DateTime(day.year, day.month,
      day.day, task.dueDate?.hour ?? 0, task.dueDate?.minute ?? 0);
}
