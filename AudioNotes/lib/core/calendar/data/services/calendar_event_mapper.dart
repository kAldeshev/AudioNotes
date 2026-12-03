import 'package:googleapis/calendar/v3.dart';

import '../../../../features/tasks/domain/entities/task.dart';
import '../../../constants/app_constants.dart';
import '../../../recurrence/domain/services/rrule_local_parts.dart';

/// When the task takes place in the calendar, or null if it has no date.
({DateTime at, bool allDay})? calendarSlot(Task task) {
  final reminder = task.reminderAt;
  if (reminder != null) return (at: reminder, allDay: false);
  final date = task.dueDate ?? task.recurrenceAt;
  if (date == null) return null;
  return (at: date, allDay: date.hour == 0 && date.minute == 0);
}

/// Event id derived from the task, so that a repeated upload can never create
/// a second event. Google allows only the characters 0-9 and a-v.
String calendarEventIdFor(String taskId) {
  final compact = taskId.replaceAll('-', '').toLowerCase();
  if (RegExp(r'^[0-9a-f]{32}$').hasMatch(compact)) return compact;
  return taskId.codeUnits
      .map((c) => c.toRadixString(16).padLeft(4, '0'))
      .join();
}

/// Copies everything the app controls from [task] to [event].
void applyTaskToEvent(Event event, Task task, String timeZone) {
  final slot = calendarSlot(task)!;
  final at = slot.at;
  event
    ..status = 'confirmed'
    ..summary = task.title
    ..description = _description(task)
    ..recurrence = _recurrence(task, at, slot.allDay)
    ..extendedProperties = (EventExtendedProperties()
      ..private = {
        'taskId': task.id,
        'projectId': task.projectId,
        'application': AppConstants.calendarAppTag,
      });
  if (slot.allDay) {
    event
      ..start =
          (EventDateTime()..date = DateTime.utc(at.year, at.month, at.day))
      ..end =
          (EventDateTime()..date = DateTime.utc(at.year, at.month, at.day + 1));
  } else {
    // Google rejects recurring events without a time zone.
    event
      ..start = (EventDateTime()
        ..dateTime = at.toUtc()
        ..timeZone = timeZone)
      ..end = (EventDateTime()
        ..dateTime = at.toUtc().add(const Duration(minutes: 30))
        ..timeZone = timeZone);
  }
}

List<String>? _recurrence(Task task, DateTime at, bool allDay) {
  final rrule = task.rrule;
  if (rrule == null || rrule.isEmpty) return null;
  // The type of UNTIL has to match the type of the event start.
  final rule = stripLocalRRuleParts(rrule).replaceFirstMapped(
    RegExp(r'UNTIL=(\d{8})(T\d{6})?Z?'),
    (m) => allDay ? 'UNTIL=${m[1]}' : 'UNTIL=${m[1]}${m[2] ?? 'T235959'}Z',
  );
  return [
    'RRULE:$rule',
    for (final ex in task.recurrenceExceptions)
      if (allDay)
        'EXDATE;VALUE=DATE:${_date(ex)}'
      else
        'EXDATE:${_utcStamp(DateTime(ex.year, ex.month, ex.day, at.hour, at.minute))}',
  ];
}

String _two(int n) => n.toString().padLeft(2, '0');

String _date(DateTime d) => '${d.year}${_two(d.month)}${_two(d.day)}';

String _utcStamp(DateTime local) {
  final d = local.toUtc();
  return '${_date(d)}T${_two(d.hour)}${_two(d.minute)}00Z';
}

String _description(Task task) {
  final buf = StringBuffer();
  buf.writeln('Project: ${task.projectId}');
  buf.writeln('Priority: ${task.priority.name}');
  buf.writeln('Category: ${task.category.name}');
  if (task.subtasks.isNotEmpty) {
    buf.writeln('Subtasks:');
    for (final s in task.subtasks) {
      final check = s.isCompleted ? '[x]' : '[ ]';
      buf.writeln('  $check ${s.title}');
    }
  }
  return buf.toString().trimRight();
}
