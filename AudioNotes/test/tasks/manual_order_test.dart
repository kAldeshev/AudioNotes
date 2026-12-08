import 'package:audio_notes/core/constants/app_constants.dart';
import 'package:audio_notes/features/notion_sync/domain/entities/tracker_info.dart';
import 'package:audio_notes/features/tasks/domain/entities/priority.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:audio_notes/features/tasks/presentation/state/tasks_state.dart';
import 'package:flutter_test/flutter_test.dart';

Task _task(String id, int day, {TaskPriority priority = TaskPriority.none}) =>
    Task(
      id: id,
      title: id,
      isCompleted: false,
      createdAt: DateTime(2026, 12, day),
      priority: priority,
    );

void main() {
  group('placeInOrder', () {
    test('moves visible ids into the places they held', () {
      // b and d are on screen; a, c, e are hidden by a filter.
      expect(
        placeInOrder(['a', 'b', 'c', 'd', 'e'], ['d', 'b']),
        ['a', 'd', 'c', 'b', 'e'],
      );
    });

    test('keeps the order when nothing moved', () {
      expect(placeInOrder(['a', 'b', 'c'], ['a', 'b', 'c']), ['a', 'b', 'c']);
    });
  });

  group('manual sort', () {
    final tasks = [_task('a', 1), _task('b', 2), _task('c', 3), _task('d', 4)];
    const info = TrackerInfo.local;

    TasksState state(Map<String, List<String>> order) => TasksState(
          tasks: tasks,
          sort: TaskSort.manual,
          manualOrder: order,
        );

    test('follows the saved order', () {
      final s = state({
        AppConstants.inboxProjectId: ['c', 'a', 'd', 'b'],
      });
      expect(s.visibleTasks(info).map((t) => t.id), ['c', 'a', 'd', 'b']);
    });

    test('tasks added since the last drag go on top, newest first', () {
      final s = state({
        AppConstants.inboxProjectId: ['a', 'b'],
      });
      expect(s.visibleTasks(info).map((t) => t.id), ['d', 'c', 'a', 'b']);
    });

    test('without a saved order it is newest first', () {
      expect(
        state(const {}).visibleTasks(info).map((t) => t.id),
        ['d', 'c', 'b', 'a'],
      );
    });

    test('the order of another project is ignored', () {
      final s = state({
        'other': ['a', 'b', 'c', 'd'],
      });
      expect(s.visibleTasks(info).map((t) => t.id), ['d', 'c', 'b', 'a']);
    });

    test('a filtered drag keeps hidden tasks in place', () {
      final s = TasksState(
        tasks: [
          _task('a', 1, priority: TaskPriority.high),
          _task('b', 2),
          _task('c', 3, priority: TaskPriority.high),
        ],
        sort: TaskSort.manual,
        priorityFilter: const {TaskPriority.high},
        manualOrder: const {
          AppConstants.inboxProjectId: ['a', 'b', 'c'],
        },
      );
      final visible = s.visibleTasks(info).map((t) => t.id).toList();
      expect(visible, ['a', 'c']);
      expect(
        placeInOrder(s.manualOrderOfProject, visible.reversed.toList()),
        ['c', 'b', 'a'],
      );
    });
  });
}
