import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/subtask.dart';
import '../../domain/entities/task.dart';
import '../../domain/services/reminder_service.dart';
import '../../domain/services/task_understanding_service.dart';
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
  final TaskUnderstandingService _understandingService;
  final ReminderService _reminderService;
  final SharedPreferences _prefs;
  final Uuid _uuid;

  TasksNotifier({
    required GetTasksUseCase getTasks,
    required AddTaskUseCase addTask,
    required ToggleTaskUseCase toggleTask,
    required DeleteTaskUseCase deleteTask,
    required UpdateTaskUseCase updateTask,
    required TaskUnderstandingService understandingService,
    required ReminderService reminderService,
    required SharedPreferences prefs,
  })  : _getTasks = getTasks,
        _addTask = addTask,
        _toggleTask = toggleTask,
        _deleteTask = deleteTask,
        _updateTask = updateTask,
        _understandingService = understandingService,
        _reminderService = reminderService,
        _prefs = prefs,
        _uuid = const Uuid(),
        super(TasksState(
          sort: _loadSort(prefs),
          filter: _loadFilter(prefs),
        )) {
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

  Future<void> addTask(String rawText, {DateTime? manualReminderAt}) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return;

    state = state.copyWith(isAddingTask: true);

    final callTime = DateTime.now();
    TaskUnderstanding understanding;
    try {
      understanding = await _understandingService
          .understand(trimmed, callTime)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      understanding = TaskUnderstanding(title: trimmed);
    }

    final reminderAt = manualReminderAt ?? understanding.reminderAt;

    final task = Task(
      id: _uuid.v4(),
      title: understanding.title,
      isCompleted: false,
      createdAt: DateTime.now(),
      dueDate: understanding.dueDate,
      priority: understanding.priority,
      subtasks: understanding.subtasks
          .map((s) => Subtask(id: _uuid.v4(), title: s.title))
          .toList(),
      category: understanding.category,
      reminderAt: reminderAt,
    );

    state = state.copyWith(
      tasks: [task, ...state.tasks],
      isAddingTask: false,
    );

    try {
      await _addTask(task);
    } catch (_) {
      state = state.copyWith(
        tasks: state.tasks.where((t) => t.id != task.id).toList(),
        errorMessage: 'Failed to save task.',
        isAddingTask: false,
      );
      return;
    }

    if (reminderAt != null) {
      try {
        await _reminderService.schedule(task.id, task.title, reminderAt);
      } catch (_) {
        state = state.copyWith(
          errorMessage: 'Task saved, but reminder failed. '
              'Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.',
        );
      }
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
      return;
    }

    try {
      await _reminderService.cancel(task.id);
    } catch (_) {}
  }

  Future<void> saveTask(Task task) async {
    final prev = state;
    state = state.copyWith(
      tasks: state.tasks.map((t) => t.id == task.id ? task : t).toList(),
    );
    try {
      await _updateTask(task);
    } catch (_) {
      state = prev;
      state = state.copyWith(errorMessage: 'Could not save changes.');
      return;
    }

    try {
      await _reminderService.cancel(task.id);
      if (task.reminderAt != null) {
        await _reminderService.schedule(task.id, task.title, task.reminderAt!);
      }
    } catch (e) {
      if (task.reminderAt != null) {
        state = state.copyWith(
          errorMessage: 'Saved, but reminder failed. '
              'Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.',
        );
      }
    }
  }

  Future<void> editTask(Task task, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    await saveTask(task.copyWith(title: trimmed));
  }

  Future<void> toggleSubtask(Task task, Subtask subtask) async {
    final updated = task.copyWith(
      subtasks: task.subtasks
          .map((s) =>
              s.id == subtask.id ? s.copyWith(isCompleted: !s.isCompleted) : s)
          .toList(),
    );
    final prev = state;
    state = state.copyWith(
      tasks: state.tasks.map((t) => t.id == task.id ? updated : t).toList(),
    );
    try {
      await _updateTask(updated);
    } catch (_) {
      state = prev;
      state = state.copyWith(errorMessage: 'Could not update subtask.');
    }
  }

  void setSort(TaskSort sort) {
    _prefs.setString('task_sort', sort.name);
    state = state.copyWith(sort: sort);
  }

  void setFilter(TaskFilter filter) {
    _prefs.setString('task_filter', filter.name);
    state = state.copyWith(filter: filter);
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }

  static TaskSort _loadSort(SharedPreferences prefs) {
    final name = prefs.getString('task_sort');
    if (name == null) return TaskSort.newestFirst;
    try {
      return TaskSort.values.firstWhere((s) => s.name == name);
    } catch (_) {
      return TaskSort.newestFirst;
    }
  }

  static TaskFilter _loadFilter(SharedPreferences prefs) {
    final name = prefs.getString('task_filter');
    if (name == null) return TaskFilter.all;
    try {
      return TaskFilter.values.firstWhere((f) => f.name == name);
    } catch (_) {
      return TaskFilter.all;
    }
  }
}
