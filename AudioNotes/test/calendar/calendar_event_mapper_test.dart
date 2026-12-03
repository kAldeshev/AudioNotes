import 'package:audio_notes/core/calendar/data/services/calendar_event_mapper.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/calendar/v3.dart';

Task _task({DateTime? due, DateTime? reminder, String? rrule}) => Task(
      id: 'A0EEBC99-9c0b-4ef8-bb6d-6bb9bd380a11',
      title: 'Task',
      isCompleted: false,
      createdAt: DateTime(2026),
      dueDate: due,
      reminderAt: reminder,
      rrule: rrule,
    );

Event _event(Task task) {
  final event = Event();
  applyTaskToEvent(event, task, 'Asia/Almaty');
  return event;
}

void main() {
  test('a task without dates has no place in the calendar', () {
    expect(calendarSlot(_task()), isNull);
  });

  test('a due date without time becomes an all-day event', () {
    final e = _event(_task(due: DateTime(2026, 12, 31)));
    expect(e.start!.toJson(), {'date': '2026-12-31'});
    expect(e.end!.toJson(), {'date': '2027-01-01'});
  });

  test('a reminder wins over the due date', () {
    final at = DateTime(2026, 12, 5, 10, 30);
    final e = _event(_task(due: DateTime(2026, 12, 31), reminder: at));
    expect(e.start!.dateTime, at.toUtc());
  });

  test('a recurring event has a time zone and a clean rule', () {
    final e = _event(_task(
      reminder: DateTime(2026, 12, 5, 10),
      rrule: 'FREQ=DAILY;UNTIL=20261231;BYHOUR=9',
    ));
    expect(e.start!.timeZone, 'Asia/Almaty');
    expect(e.recurrence, ['RRULE:FREQ=DAILY;UNTIL=20261231T235959Z']);
  });

  test('the event id is stable and allowed by Google', () {
    expect(calendarEventIdFor(_task().id), 'a0eebc999c0b4ef8bb6d6bb9bd380a11');
    expect(calendarEventIdFor('xyz'), matches(RegExp(r'^[0-9a-v]{5,}$')));
  });
}
