import 'package:audio_notes/features/notion_sync/domain/entities/tracker_info.dart';
import 'package:audio_notes/features/tasks/domain/entities/priority.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:audio_notes/features/tasks/presentation/state/tasks_state.dart';
import 'package:flutter_test/flutter_test.dart';

Task _task(
  String id, {
  DateTime? due,
  TaskPriority priority = TaskPriority.none,
  String? status,
  bool done = false,
}) =>
    Task(
      id: id,
      title: id,
      isCompleted: done,
      createdAt: DateTime(2026),
      dueDate: due,
      priority: priority,
      status: status,
    );

void main() {
  // Thursday.
  final now = DateTime(2026, 12, 3, 15);

  test('due buckets follow the chosen first day of the week', () {
    bool m(DueFilter f, DateTime? d) => f.matches(d, now);
    expect(m(DueFilter.today, DateTime(2026, 12, 3, 9)), isTrue);
    expect(m(DueFilter.tomorrow, DateTime(2026, 12, 4)), isTrue);
    expect(m(DueFilter.thisWeek, DateTime(2026, 11, 30)), isTrue);
    expect(m(DueFilter.thisWeek, DateTime(2026, 12, 6)), isTrue);
    expect(m(DueFilter.thisWeek, DateTime(2026, 12, 7)), isFalse);
    expect(m(DueFilter.nextWeek, DateTime(2026, 12, 7)), isTrue);
    expect(m(DueFilter.nextWeek, DateTime(2026, 12, 13)), isTrue);
    expect(m(DueFilter.other, DateTime(2026, 12, 14)), isTrue);
    expect(m(DueFilter.other, DateTime(2026, 11, 29)), isTrue);
    expect(m(DueFilter.other, null), isTrue);
    expect(m(DueFilter.other, DateTime(2026, 12, 9)), isFalse);

    // Weeks that start on Sunday: Sun 29 Nov – Sat 5 Dec.
    bool s(DueFilter f, DateTime d) =>
        f.matches(d, now, firstWeekday: DateTime.sunday);
    expect(s(DueFilter.thisWeek, DateTime(2026, 11, 29)), isTrue);
    expect(s(DueFilter.thisWeek, DateTime(2026, 12, 5)), isTrue);
    expect(s(DueFilter.thisWeek, DateTime(2026, 12, 6)), isFalse);
    expect(s(DueFilter.nextWeek, DateTime(2026, 12, 6)), isTrue);
    expect(s(DueFilter.nextWeek, DateTime(2026, 12, 12)), isTrue);
    expect(s(DueFilter.other, DateTime(2026, 12, 13)), isTrue);
    expect(s(DueFilter.other, DateTime(2026, 11, 28)), isTrue);
  });

  test('filters combine, and a status of another database is ignored', () {
    final state = TasksState(
      currentProjectId: 'p',
      tasks: [
        _task('a', priority: TaskPriority.high, status: 'In progress'),
        _task('b', priority: TaskPriority.high, done: true),
        _task('c', priority: TaskPriority.low, status: 'In progress'),
      ].map((t) => t.copyWith(projectId: 'p')).toList(),
    );
    List<String> ids(TasksState s) =>
        s.visibleTasks(TrackerInfo.local).map((t) => t.id).toList()..sort();

    expect(
        ids(state.copyWith(priorityFilter: {TaskPriority.high})), ['a', 'b']);
    expect(
      ids(state.copyWith(
        priorityFilter: {TaskPriority.high},
        statusFilter: {'In progress'},
      )),
      ['a'],
    );
    // Completion decides the status shown for a task without one.
    expect(ids(state.copyWith(statusFilter: {'Done'})), ['b']);
    final foreign = state.copyWith(statusFilter: {'Waiting'});
    expect(ids(foreign), ['a', 'b', 'c']);
    expect(foreign.hasFilters(TrackerInfo.local), isFalse);
    // Several values of one filter mean "any of them".
    expect(
      ids(state.copyWith(statusFilter: {'In progress', 'Done', 'Waiting'})),
      ['a', 'b', 'c'],
    );
    expect(
      ids(state.copyWith(
        priorityFilter: {TaskPriority.low, TaskPriority.medium},
      )),
      ['c'],
    );
  });
}
