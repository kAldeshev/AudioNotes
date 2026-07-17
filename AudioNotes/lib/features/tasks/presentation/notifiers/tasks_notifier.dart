import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/calendar/domain/entities/sync_queue_entry.dart';
import '../../../../core/calendar/domain/services/calendar_sync_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/project.dart';
import '../../domain/entities/subtask.dart';
import '../../domain/entities/task.dart';
import '../../domain/repositories/project_repository.dart';
import '../../domain/services/reminder_service.dart';
import '../../domain/services/task_understanding_service.dart';
import '../../domain/usecases/add_task_usecase.dart';
import '../../domain/usecases/delete_task_usecase.dart';
import '../../domain/usecases/get_tasks_usecase.dart';
import '../../domain/usecases/update_task_usecase.dart';
import '../state/tasks_state.dart';

class TasksNotifier extends StateNotifier<TasksState> {
  final GetTasksUseCase _getTasks;
  final AddTaskUseCase _addTask;
  final DeleteTaskUseCase _deleteTask;
  final UpdateTaskUseCase _updateTask;
  final TaskUnderstandingService _understandingService;
  final ReminderService _reminderService;
  final SharedPreferences _prefs;
  final ProjectRepository _projectRepository;
  final CalendarSyncService? _calendarSync;
  final Uuid _uuid;

  TasksNotifier({
    required GetTasksUseCase getTasks,
    required AddTaskUseCase addTask,
    required DeleteTaskUseCase deleteTask,
    required UpdateTaskUseCase updateTask,
    required TaskUnderstandingService understandingService,
    required ReminderService reminderService,
    required SharedPreferences prefs,
    required ProjectRepository projectRepository,
    CalendarSyncService? calendarSync,
  })  : _getTasks = getTasks,
        _addTask = addTask,
        _deleteTask = deleteTask,
        _updateTask = updateTask,
        _understandingService = understandingService,
        _reminderService = reminderService,
        _prefs = prefs,
        _projectRepository = projectRepository,
        _calendarSync = calendarSync,
        _uuid = const Uuid(),
        super(TasksState(
          sort: _loadSort(prefs),
          filter: _loadFilter(prefs),
          currentProjectId:
              prefs.getString(AppConstants.currentProjectPrefKey) ??
                  AppConstants.inboxProjectId,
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

  Future<void> addTask(
    String rawText, {
    DateTime? manualReminderAt,
    String? projectIdOverride,
  }) async {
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

    // Resolve project: override → AI match → current project
    String resolvedProjectId = projectIdOverride ?? state.currentProjectId;

    if (projectIdOverride == null && understanding.projectName != null) {
      try {
        final projects = await _projectRepository.getProjects();
        Project? match;
        for (final p in projects) {
          if (p.name.toLowerCase() ==
              understanding.projectName!.toLowerCase()) {
            match = p;
            break;
          }
        }
        if (match != null) {
          resolvedProjectId = match.id;
        } else {
          // Suspend: store pending task; screen will show create-project dialog
          final pending = Task(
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
            projectId: state.currentProjectId,
          );
          state = state.copyWith(
            pendingTask: pending,
            pendingProjectName: understanding.projectName,
            isAddingTask: false,
          );
          return;
        }
      } catch (_) {
        // On error resolving projects, fall back to current project
      }
    }

    await _createAndSaveTask(
      understanding: understanding,
      reminderAt: reminderAt,
      projectId: resolvedProjectId,
    );
  }

  Future<void> confirmPendingTaskCreateProject(
    String projectName,
    int color,
  ) async {
    final pending = state.pendingTask;
    if (pending == null) return;

    // Create the new project
    final project = Project(
      id: _uuid.v4(),
      name: projectName.trim(),
      createdAt: DateTime.now(),
      color: color,
    );
    try {
      await _projectRepository.addProject(project);
    } catch (_) {
      // Creation failed; save task to current project anyway
    }

    final task = pending.copyWith(projectId: project.id);
    state = state.copyWith(
      pendingTask: null,
      pendingProjectName: null,
    );

    await _persistTask(task);
  }

  Future<void> dismissPendingTask() async {
    final pending = state.pendingTask;
    if (pending == null) return;

    state = state.copyWith(
      pendingTask: null,
      pendingProjectName: null,
    );

    await _persistTask(pending);
  }

  // Shared helper: optimistic-add + persist + schedule reminder
  Future<void> _createAndSaveTask({
    required TaskUnderstanding understanding,
    required DateTime? reminderAt,
    required String projectId,
  }) async {
    final now = DateTime.now();
    final task = Task(
      id: _uuid.v4(),
      title: understanding.title,
      isCompleted: false,
      createdAt: now,
      dueDate: understanding.dueDate,
      priority: understanding.priority,
      subtasks: understanding.subtasks
          .map((s) => Subtask(id: _uuid.v4(), title: s.title))
          .toList(),
      category: understanding.category,
      reminderAt: reminderAt,
      projectId: projectId,
      lastModified: now,
    );

    state = state.copyWith(
      tasks: [task, ...state.tasks],
      isAddingTask: false,
    );

    await _persistTask(task);
  }

  Future<void> _persistTask(Task task) async {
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

    if (task.reminderAt != null) {
      try {
        await _reminderService.schedule(task.id, task.title, task.reminderAt!);
      } catch (_) {
        state = state.copyWith(
          errorMessage: 'Task saved, but reminder failed. '
              'Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.',
        );
      }
      unawaited(
        _calendarSync
            ?.enqueueTask(task, SyncOperation.create)
            .catchError((_) {}),
      );
    }
  }

  Future<void> toggleTask(Task task) async {
    final updated = task.copyWith(
      isCompleted: !task.isCompleted,
      lastModified: DateTime.now(),
    );
    state = state.copyWith(
      tasks: state.tasks.map((t) => t.id == task.id ? updated : t).toList(),
    );

    try {
      await _updateTask(updated);
    } catch (_) {
      state = state.copyWith(
        tasks: state.tasks.map((t) => t.id == task.id ? task : t).toList(),
        errorMessage: 'Failed to update task.',
      );
    }
  }

  Future<void> deleteTask(Task task) async {
    // Enqueue calendar delete BEFORE DB removal so payload preserves calendarEventId
    if (task.calendarEventId != null) {
      unawaited(
        _calendarSync
            ?.enqueueTask(task, SyncOperation.delete)
            .catchError((_) {}),
      );
    }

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
    final updated = task.copyWith(lastModified: DateTime.now());
    final prev = state;
    state = state.copyWith(
      tasks: state.tasks.map((t) => t.id == task.id ? updated : t).toList(),
    );
    try {
      await _updateTask(updated);
    } catch (_) {
      state = prev;
      state = state.copyWith(errorMessage: 'Could not save changes.');
      return;
    }

    try {
      await _reminderService.cancel(updated.id);
      if (updated.reminderAt != null) {
        await _reminderService.schedule(
            updated.id, updated.title, updated.reminderAt!);
      }
    } catch (e) {
      if (updated.reminderAt != null) {
        state = state.copyWith(
          errorMessage: 'Saved, but reminder failed. '
              'Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.',
        );
      }
    }

    unawaited(
      _calendarSync
          ?.enqueueTask(updated, SyncOperation.update)
          .catchError((_) {}),
    );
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

  void setCurrentProject(String id) {
    _prefs.setString(AppConstants.currentProjectPrefKey, id);
    state = state.copyWith(
      currentProjectId: id,
      pendingTask: null,
      pendingProjectName: null,
    );
  }

  void setSort(TaskSort sort) {
    _prefs.setString('task_sort', sort.name);
    state = state.copyWith(sort: sort);
  }

  void setFilter(TaskFilter filter) {
    _prefs.setString('task_filter', filter.name);
    state = state.copyWith(filter: filter);
  }

  Future<void> triggerCalendarSync() async {
    unawaited(_calendarSync?.triggerFullSync().catchError((_) {}));
    await loadTasks();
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
