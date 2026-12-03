import 'package:audio_notes/core/recurrence/data/services/occurrence_generator_impl.dart';
import 'package:audio_notes/core/recurrence/data/services/rrule_generator_impl.dart';
import 'package:audio_notes/core/recurrence/data/services/rrule_parser_impl.dart';
import 'package:audio_notes/core/recurrence/domain/services/recurring_task_planner.dart';
import 'package:audio_notes/core/recurrence/domain/services/rrule_local_parts.dart';
import 'package:audio_notes/features/tasks/domain/entities/subtask.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = RRuleParserImpl();
  const planner = RecurringTaskPlanner(
    parser,
    RRuleGeneratorImpl(),
    OccurrenceGeneratorImpl(parser),
  );

  Task series(String rrule, DateTime due) => planner.start(
        Task(
          id: 's',
          title: 'Report',
          isCompleted: false,
          createdAt: due,
          dueDate: due,
          isRecurring: true,
          rrule: rrule,
          subtasks: const [Subtask(id: 'a', title: 'x', isCompleted: true)],
        ),
        due,
      );

  test('creates every missed day once', () {
    var task = series('FREQ=DAILY', DateTime(2026, 3, 27, 9, 30));
    final now = DateTime(2026, 3, 30, 8);
    final days = planner.dueDays(task, now);
    expect(days, [for (var d = 28; d <= 30; d++) DateTime(2026, 3, d)]);
    var id = 0;
    for (final day in days) {
      task = planner.advance(task, day, now, () => '${id++}').next;
    }
    expect(task.dueDate, DateTime(2026, 3, 30, 9, 30));
    expect(planner.dueDays(task, now), isEmpty);
  });

  test('waits for the time of day', () {
    final task = series('FREQ=DAILY;BYHOUR=9;BYMINUTE=0', DateTime(2026, 3));
    expect(planner.dueDays(task, DateTime(2026, 3, 2, 8, 59)), isEmpty);
    expect(planner.dueDays(task, DateTime(2026, 3, 2, 9, 1)), hasLength(1));
  });

  test('nothing happens before the start date', () {
    final task = series('FREQ=DAILY;X-START=20260310', DateTime(2026, 3));
    expect(task.dueDate, DateTime(2026, 3, 10));
    expect(planner.dueDays(task, DateTime(2026, 3, 10, 12)), isEmpty);
    expect(planner.dueDays(task, DateTime(2026, 3, 11, 12)), hasLength(1));
  });

  test('every second week on chosen weekdays', () {
    // 2 March 2026 is a Monday.
    final task =
        series('FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,TH', DateTime(2026, 3, 2));
    expect(planner.dueDays(task, DateTime(2026, 3, 20)), [
      DateTime(2026, 3, 5),
      DateTime(2026, 3, 16),
      DateTime(2026, 3, 19),
    ]);
  });

  test('keeps the week parity across instances', () {
    var task =
        series('FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,TH', DateTime(2026, 3, 2));
    final got = <DateTime>[];
    for (var d = 3; d <= 31; d++) {
      final now = DateTime(2026, 3, d, 12);
      for (final day in planner.dueDays(task, now)) {
        got.add(day);
        task = planner.advance(task, day, now, () => 'n').next;
      }
    }
    expect(got.map((d) => d.day), [5, 16, 19, 30]);
  });

  test('count and until end the series', () {
    final counted = series('FREQ=DAILY;COUNT=3', DateTime(2026, 3));
    expect(planner.dueDays(counted, DateTime(2026, 3, 20)), hasLength(2));
    final until =
        series('FREQ=DAILY;UNTIL=20260303T000000Z', DateTime(2026, 3));
    expect(planner.dueDays(until, DateTime(2026, 3, 20)), hasLength(2));
  });

  test('monthly and yearly', () {
    final monthly = series('FREQ=MONTHLY;BYMONTHDAY=10', DateTime(2026, 1, 10));
    expect(planner.dueDays(monthly, DateTime(2026, 3, 11)).map((d) => d.month),
        [2, 3]);
    final yearly =
        series('FREQ=YEARLY;BYMONTH=3;BYMONTHDAY=8', DateTime(2025, 3, 8));
    expect(
        planner.dueDays(yearly, DateTime(2026, 3, 9)), [DateTime(2026, 3, 8)]);
  });

  test('a new instance starts fresh and the old one keeps its state', () {
    final done = series('FREQ=DAILY', DateTime(2026, 3)).copyWith(
        isCompleted: true, status: 'Done', reminderAt: DateTime(2026, 3, 1, 9));
    final step = planner.advance(
        done, DateTime(2026, 3, 2), DateTime(2026, 3, 2, 1), () => 'n');
    expect(step.previous.isCompleted, isTrue);
    expect(step.previous.isRecurring, isFalse);
    expect(step.previous.reminderAt, isNull);
    expect(step.next.id, 's');
    expect(step.next.isCompleted, isFalse);
    expect(step.next.status, isNull);
    expect(step.next.reminderAt, DateTime(2026, 3, 2, 9));
    expect(step.next.subtasks.single.isCompleted, isFalse);
  });

  test('app-only parts are not sent to calendars', () {
    expect(
        stripLocalRRuleParts('FREQ=DAILY;BYHOUR=9;BYMINUTE=0;X-START=20260310'),
        'FREQ=DAILY');
  });
}
