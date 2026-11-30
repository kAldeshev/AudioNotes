import 'dart:async';

import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/calendar/domain/entities/sync_queue_entry.dart';
import '../../../../core/calendar/domain/services/calendar_sync_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/recurrence/domain/entities/recurrence_edit_scope.dart';
import '../../../../core/recurrence/domain/entities/recurrence_rule.dart';
import '../../../../core/recurrence/domain/services/occurrence_generator.dart';
import '../../../../core/recurrence/domain/services/rrule_generator.dart';
import '../../../../core/widget/widget_sync_service.dart';
import '../../../shared_projects/domain/repositories/shared_project_repository.dart';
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
  final RRuleGenerator? _rruleGenerator;
  final OccurrenceGenerator? _occurrenceGenerator;
  final Uuid _uuid;

  // Shared project sync — all nullable; Firestore not required for local operation.
  final SharedProjectRepository? _sharedRepo;
  final String? Function()? _getFirebaseUid;
  final Set<String> Function()? _getSharedProjectIds;

  late final WidgetSyncService _widgetSync;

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
    RRuleGenerator? rruleGenerator,
    OccurrenceGenerator? occurrenceGenerator,
    SharedProjectRepository? sharedRepo,
    String? Function()? getFirebaseUid,
    Set<String> Function()? getSharedProjectIds,
  })  : _getTasks = getTasks,
        _addTask = addTask,
        _deleteTask = deleteTask,
        _updateTask = updateTask,
        _understandingService = understandingService,
        _reminderService = reminderService,
        _prefs = prefs,
        _projectRepository = projectRepository,
        _calendarSync = calendarSync,
        _rruleGenerator = rruleGenerator,
        _occurrenceGenerator = occurrenceGenerator,
        _sharedRepo = sharedRepo,
        _getFirebaseUid = getFirebaseUid,
        _getSharedProjectIds = getSharedProjectIds,
        _uuid = const Uuid(),
        super(TasksState(
          sort: _loadSort(prefs),
          filter: _loadFilter(prefs),
          currentProjectId:
              prefs.getString(AppConstants.currentProjectPrefKey) ??
                  AppConstants.inboxProjectId,
        )) {
    _widgetSync = WidgetSyncService(prefs);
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
    RecurrenceRule? recurrenceRule,
  }) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return;

    state = state.copyWith(isAddingTask: true, errorMessage: null);

    final callTime = DateTime.now();
    TaskUnderstanding understanding;
    try {
      understanding = await _understandingService
          .understand(trimmed, callTime)
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      understanding = TaskUnderstanding(title: trimmed);
      state = state.copyWith(
        errorMessage: 'AI analysis failed. The task was saved as plain text; '
            'check the AI key and internet connection.',
      );
    }

    final reminderAt = manualReminderAt ?? understanding.reminderAt;

    // Prefer explicitly passed rule over AI-detected one
    final effectiveRule = recurrenceRule ?? understanding.recurrenceRule;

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
      recurrenceRule: effectiveRule,
    );
  }

  Future<void> confirmPendingTaskCreateProject(
    String projectName,
    int color,
  ) async {
    final pending = state.pendingTask;
    if (pending == null) return;

    final project = Project(
      id: _uuid.v4(),
      name: projectName.trim(),
      createdAt: DateTime.now(),
      color: color,
    );
    try {
      await _projectRepository.addProject(project);
    } catch (_) {}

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

  Future<void> _createAndSaveTask({
    required TaskUnderstanding understanding,
    required DateTime? reminderAt,
    required String projectId,
    RecurrenceRule? recurrenceRule,
  }) async {
    final now = DateTime.now();
    var task = Task(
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

    if (recurrenceRule != null && _rruleGenerator != null) {
      task = task.copyWith(
        isRecurring: true,
        rrule: _rruleGenerator.generate(recurrenceRule),
      );
    }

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

    if (task.isRecurring && task.reminderAt != null) {
      _scheduleRecurringNotifications(task);
    } else if (task.reminderAt != null) {
      try {
        await _reminderService.schedule(task.id, task.title, task.reminderAt!);
      } catch (_) {
        state = state.copyWith(
          errorMessage: 'Task saved, but reminder failed. '
              'Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.',
        );
      }
    }

    unawaited(
      _calendarSync?.enqueueTask(task, SyncOperation.create).catchError((_) {}),
    );

    _syncTaskToFirestore(task);
    _pushWidgetCount();
  }

  void _scheduleRecurringNotifications(Task task) {
    if (_occurrenceGenerator == null) return;
    final window = DateTimeRange(
      start: DateTime.now(),
      end: DateTime.now().add(const Duration(days: 365)),
    );
    final times = _occurrenceGenerator.generate(task, window);
    unawaited(
      _reminderService
          .scheduleRecurringOccurrences(task.id, task.title, times)
          .catchError((_) {}),
    );
  }

  Future<void> toggleTask(Task task) async {
    final now = DateTime.now();
    final isCompleting = !task.isCompleted;
    final updated = task.copyWith(
      isCompleted: isCompleting,
      completedAt: isCompleting ? now : null,
      lastModified: now,
    );
    state = state.copyWith(
      tasks: state.tasks.map((t) => t.id == task.id ? updated : t).toList(),
    );

    try {
      await _updateTask(updated);
      _syncTaskToFirestore(updated);
      _pushWidgetCount();
    } catch (_) {
      state = state.copyWith(
        tasks: state.tasks.map((t) => t.id == task.id ? task : t).toList(),
        errorMessage: 'Failed to update task.',
      );
    }
  }

  Future<void> deleteTask(Task task) async {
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

    if (task.isOccurrence && task.occurrenceDate != null) {
      // Add the occurrence date to the parent's exceptions
      final parentId = task.parentRecurringTaskId;
      if (parentId != null) {
        final parentIdx = state.tasks.indexWhere((t) => t.id == parentId);
        if (parentIdx >= 0) {
          final parent = state.tasks[parentIdx];
          final updatedParent = parent.copyWith(
            recurrenceExceptions: [
              ...parent.recurrenceExceptions,
              task.occurrenceDate!,
            ],
            lastModified: DateTime.now(),
          );
          state = state.copyWith(
            tasks: state.tasks
                .map((t) => t.id == parentId ? updatedParent : t)
                .toList(),
          );
          try {
            await _updateTask(updatedParent);
          } catch (_) {}
        }
      }
    } else if (task.isRecurring) {
      unawaited(_reminderService.cancelRecurring(task.id).catchError((_) {}));
    }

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

    _deleteTaskFromFirestore(task.id, task.projectId);
    _pushWidgetCount();
  }

  Future<void> saveTask(
    Task task, {
    RecurrenceEditScope? editScope,
  }) async {
    final updated = task.copyWith(lastModified: DateTime.now());

    if (editScope == RecurrenceEditScope.thisOccurrence) {
      await _saveAsOccurrence(updated);
      return;
    }

    // entireSeries, thisAndFuture (treated as entireSeries for now), or null
    final prev = state;
    state = state.copyWith(
      tasks: state.tasks.map((t) => t.id == task.id ? updated : t).toList(),
    );
    try {
      await _updateTask(updated);
      _syncTaskToFirestore(updated);
    } catch (_) {
      state = prev;
      state = state.copyWith(errorMessage: 'Could not save changes.');
      return;
    }

    try {
      if (updated.isRecurring) {
        await _reminderService.cancelRecurring(updated.id);
        if (updated.reminderAt != null) {
          _scheduleRecurringNotifications(updated);
        }
      } else {
        await _reminderService.cancel(updated.id);
        if (updated.reminderAt != null) {
          await _reminderService.schedule(
              updated.id, updated.title, updated.reminderAt!);
        }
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

  Future<void> _saveAsOccurrence(Task updated) async {
    // Find the master task (either updated itself or its parent)
    final masterId = updated.isOccurrence
        ? updated.parentRecurringTaskId ?? updated.id
        : updated.id;

    final masterIdx = state.tasks.indexWhere((t) => t.id == masterId);
    if (masterIdx < 0) return;

    final master = state.tasks[masterIdx];
    final occurrenceDate =
        updated.occurrenceDate ?? updated.reminderAt ?? updated.createdAt;

    // Create exception occurrence row
    final occurrence = updated
        .copyWith(
            // New ID for the exception row
            )
        .copyWith(
          isOccurrence: true,
          isRecurring: false,
          rrule: null,
          parentRecurringTaskId: masterId,
          occurrenceDate: occurrenceDate,
        );
    // Use a fresh id for the stored occurrence
    final storedOccurrence = Task(
      id: _uuid.v4(),
      title: occurrence.title,
      isCompleted: occurrence.isCompleted,
      completedAt: occurrence.completedAt,
      createdAt: occurrence.createdAt,
      dueDate: occurrence.dueDate,
      priority: occurrence.priority,
      subtasks: occurrence.subtasks,
      category: occurrence.category,
      reminderAt: occurrence.reminderAt,
      projectId: occurrence.projectId,
      calendarEventId: occurrence.calendarEventId,
      calendarSyncState: occurrence.calendarSyncState,
      lastModified: DateTime.now(),
      isOccurrence: true,
      parentRecurringTaskId: masterId,
      occurrenceDate: occurrenceDate,
    );

    // Add occurrenceDate to master's exceptions so the virtual occurrence is hidden
    final updatedMaster = master.copyWith(
      recurrenceExceptions: [
        ...master.recurrenceExceptions,
        occurrenceDate,
      ],
      lastModified: DateTime.now(),
    );

    state = state.copyWith(
      tasks: [
        storedOccurrence,
        ...state.tasks.map((t) => t.id == masterId ? updatedMaster : t),
      ],
    );

    try {
      await _addTask(storedOccurrence);
      await _updateTask(updatedMaster);
    } catch (_) {
      state = state.copyWith(errorMessage: 'Could not save occurrence.');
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
      _syncTaskToFirestore(updated);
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

  // ── Firestore sync helpers ─────────────────────────────────────────────────

  void _pushWidgetCount() {
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final todayEnd = todayStart.add(const Duration(days: 1));
    final count = state.tasks.where((t) {
      if (t.isCompleted) return false;
      final due = t.dueDate;
      if (due == null) return false;
      return due.isAfter(todayStart) && due.isBefore(todayEnd);
    }).length;
    unawaited(_widgetSync.updateTodayCount(count).catchError((_) {}));
  }

  void _syncTaskToFirestore(Task task) {
    if (_sharedRepo == null || _getFirebaseUid == null) return;
    final uid = _getFirebaseUid();
    if (uid == null) return;
    final sharedIds = _getSharedProjectIds?.call() ?? {};
    if (!sharedIds.contains(task.projectId)) return;
    unawaited(
      _sharedRepo.syncTask(task, task.projectId, uid).catchError((_) {}),
    );
  }

  void _deleteTaskFromFirestore(String taskId, String projectId) {
    if (_sharedRepo == null || _getFirebaseUid == null) return;
    final uid = _getFirebaseUid();
    if (uid == null) return;
    final sharedIds = _getSharedProjectIds?.call() ?? {};
    if (!sharedIds.contains(projectId)) return;
    unawaited(
      _sharedRepo.deleteTask(taskId, projectId).catchError((_) {}),
    );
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
