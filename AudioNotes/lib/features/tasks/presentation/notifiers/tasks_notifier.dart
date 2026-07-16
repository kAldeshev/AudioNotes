import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/task.dart';
import '../../domain/usecases/add_task_usecase.dart';
import '../../domain/usecases/delete_task_usecase.dart';
import '../../domain/usecases/get_tasks_usecase.dart';
import '../../domain/usecases/toggle_task_usecase.dart';
import '../../domain/usecases/update_task_usecase.dart';
import '../state/tasks_state.dart';

class TasksNotifier extends StateNotifier<TasksState> {
  final GetTasksUseCase _getTasks;
  final AddTaskUseCase _addTask;
  final ToggleTaskUseCase _toggleTask;
  final DeleteTaskUseCase _deleteTask;
  final UpdateTaskUseCase _updateTask;
  final Uuid _uuid;

  TasksNotifier({
    required GetTasksUseCase getTasks,
    required AddTaskUseCase addTask,
    required ToggleTaskUseCase toggleTask,
    required DeleteTaskUseCase deleteTask,
    required UpdateTaskUseCase updateTask,
  })  : _getTasks = getTasks,
        _addTask = addTask,
        _toggleTask = toggleTask,
        _deleteTask = deleteTask,
        _updateTask = updateTask,
        _uuid = const Uuid(),
        super(const TasksState()) {
    loadTasks();
  }

  Future<void> loadTasks() async {
    state = state.copyWith(isLoading: true);
    try {
      final tasks = await _getTasks();
      state = state.copyWith(tasks: tasks, isLoading: false);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load tasks. Please restart the app.',
      );
    }
  }

  Future<void> addTask(String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final task = Task(
      id: _uuid.v4(),
      title: trimmed,
      isCompleted: false,
      createdAt: DateTime.now(),
    );

    // Optimistic update — prepend immediately for instant feedback
    state = state.copyWith(tasks: [task, ...state.tasks]);

    try {
      await _addTask(task);
    } catch (_) {
      // Roll back on failure
      state = state.copyWith(
        tasks: state.tasks.where((t) => t.id != task.id).toList(),
        errorMessage: 'Failed to save task.',
      );
    }
  }

  Future<void> toggleTask(Task task) async {
    final updated = task.copyWith(isCompleted: !task.isCompleted);
    state = state.copyWith(
      tasks: state.tasks.map((t) => t.id == task.id ? updated : t).toList(),
    );

    try {
      await _toggleTask(task);
    } catch (_) {
      // Roll back
      state = state.copyWith(
        tasks: state.tasks.map((t) => t.id == task.id ? task : t).toList(),
        errorMessage: 'Failed to update task.',
      );
    }
  }

  Future<void> deleteTask(Task task) async {
    final previousTasks = List<Task>.from(state.tasks);
    state = state.copyWith(
      tasks: state.tasks.where((t) => t.id != task.id).toList(),
    );

    try {
      await _deleteTask(task.id);
    } catch (_) {
      state = state.copyWith(
        tasks: previousTasks,
        errorMessage: 'Failed to delete task.',
      );
    }
  }

  Future<void> editTask(Task task, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final updated = task.copyWith(title: trimmed);
    final prev = state;
    state = state.copyWith(
      tasks: state.tasks.map((t) => t.id == task.id ? updated : t).toList(),
    );
    try {
      await _updateTask(updated);
    } catch (_) {
      state = prev;
      state = state.copyWith(errorMessage: 'Could not save changes.');
    }
  }

  void clearError() {
    state = state.copyWith();
  }
}
