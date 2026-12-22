import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/calendar/domain/entities/sync_queue_entry.dart';
import '../../../../core/calendar/domain/services/calendar_sync_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/recurrence/domain/entities/recurrence_edit_scope.dart';
import '../../../../core/recurrence/domain/entities/recurrence_rule.dart';
import '../../../../core/recurrence/domain/services/occurrence_generator.dart';
import '../../../../core/recurrence/domain/services/recurring_task_planner.dart';
import '../../../../core/recurrence/domain/services/rrule_generator.dart';
import '../../../../core/widget/widget_sync_service.dart';
import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../../shared_projects/domain/repositories/shared_project_repository.dart';
import '../../domain/entities/persistent_reminders.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/project.dart';
import '../../domain/entities/subtask.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_category.dart';
import '../../domain/repositories/project_repository.dart';
import '../../domain/services/reminder_service.dart';
import '../../domain/services/task_understanding_service.dart';
import '../../domain/usecases/add_task_usecase.dart';
import '../../domain/usecases/delete_task_usecase.dart';
import '../../domain/usecases/get_tasks_usecase.dart';
import '../../domain/usecases/update_task_usecase.dart';
import '../state/persistent_reminders_store.dart';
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
  final Future<void> Function(String taskId)? _onTaskDeleted;
  final RecurringTaskPlanner? _planner;
  final Future<void> Function(String taskId, String newTaskId)? _relinkTask;

  /// Keeps external sync from running at the same time.
  final Future<bool> Function(Future<bool> Function())? _exclusive;
  final TrackerInfo Function(String projectId)? _trackerInfo;

  final _widgetSync = const WidgetSyncService();
  StreamSubscription<void>? _doneSub;

  /// Set once the first load is done, so reminder taps find their tasks.
  bool _loaded = false;

  /// Tasks whose reminders were already stopped after they were done.
  final _stoppedReminders = <String>{};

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
    Future<void> Function(String taskId)? onTaskDeleted,
    RecurringTaskPlanner? planner,
    Future<void> Function(String taskId, String newTaskId)? relinkTask,
    Future<bool> Function(Future<bool> Function())? exclusive,
    TrackerInfo Function(String projectId)? trackerInfo,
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
        _onTaskDeleted = onTaskDeleted,
        _planner = planner,
        _relinkTask = relinkTask,
        _exclusive = exclusive,
        _trackerInfo = trackerInfo,
        _uuid = const Uuid(),
        super(TasksState(
          sort: _loadSort(prefs),
          manualOrder: _loadManualOrder(prefs),
          priorityFilter: _byNames(TaskPriority.values, prefs, _priorityKey),
          statusFilter: _names(prefs, _statusKey).toSet(),
          dueFilter: _byNames(DueFilter.values, prefs, _dueKey),
          currentProjectId:
              prefs.getString(AppConstants.currentProjectPrefKey) ??
                  AppConstants.inboxProjectId,
        )) {
    _doneSub = _reminderService.doneTapped.listen((_) => _applyDoneTaps());
    loadTasks().then((_) {
      _loaded = true;
      createDueRecurringTasks();
      _applyDoneTaps();
    });
  }

  @override
  void dispose() {
    _doneSub?.cancel();
    super.dispose();
  }

  PersistentReminders get _persistent => PersistentRemindersStore.read(_prefs);

  /// The reminder of [task] and, for a high-priority one, its repeats.
  Future<void> _scheduleReminder(Task task) async {
    if (task.isCompleted) {
      await _reminderService.cancel(task.id);
      return;
    }
    _stoppedReminders.remove(task.id);
    await _reminderService.schedule(task.id, task.title, task.reminderAt!);
    await _scheduleFollowUps(task);
  }

  Future<void> _scheduleFollowUps(Task task) async {
    final settings = _persistent;
    if (!settings.appliesTo(task)) {
      await _reminderService.cancelFollowUps(task.id);
      return;
    }
    await _reminderService.scheduleFollowUps(
      task.id,
      task.title,
      settings.followUps(task.reminderAt!, DateTime.now()),
    );
  }

  /// Applies new repeat settings, changed from [old], to reminders whose
  /// repeats are still ahead.
  Future<void> rescheduleFollowUps(PersistentReminders old) async {
    final settings = _persistent;
    final now = DateTime.now();
    for (final task in state.tasks) {
      final at = task.reminderAt;
      if (at == null ||
          task.isRecurring ||
          task.priority != TaskPriority.high ||
          !(old.pendingAfter(at, now) || settings.pendingAfter(at, now))) {
        continue;
      }
      try {
        await _scheduleFollowUps(task);
      } catch (_) {}
    }
  }

  /// Marks tasks done whose reminder "Done" button was tapped.
  Future<void> _applyDoneTaps() async {
    if (!_loaded || !mounted) return;
    for (final id in _reminderService.takeDone()) {
      final task = state.tasks.where((t) => t.id == id).firstOrNull;
      if (task != null && !task.isCompleted) {
        await toggleTask(task);
      } else {
        unawaited(_reminderService.cancelFollowUps(id).catchError((_) {}));
      }
    }
  }

  /// A done task must not ring; one opened again must.
  void _updateReminder(Task task) {
    if (task.reminderAt == null || task.isRecurring) return;
    unawaited(_scheduleReminder(task).catchError((_) {}));
  }

  /// Stops reminders of tasks finished elsewhere, e.g. in Notion, and
  /// restores them if the task is opened again.
  void _syncRemindersOfDoneTasks() {
    final settings = _persistent;
    final now = DateTime.now();
    for (final task in state.tasks) {
      final at = task.reminderAt;
      if (at == null || task.isRecurring) continue;
      if (!task.isCompleted) {
        if (_stoppedReminders.contains(task.id)) _updateReminder(task);
        continue;
      }
      final waiting = at.isAfter(now) ||
          (task.priority == TaskPriority.high &&
              settings.pendingAfter(at, now));
      if (waiting && _stoppedReminders.add(task.id)) _updateReminder(task);
    }
  }

  Future<void> loadTasks() async {
    state = state.copyWith(isLoading: true);
    try {
      final tasks = await _getTasks();
      state = state.copyWith(tasks: tasks, isLoading: false);
      _syncRemindersOfDoneTasks();
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: tr('Failed to load tasks. Please restart the app.'),
      );
    }
  }

  /// Creates instances of recurring tasks whose day has come, including those
  /// missed while the app was closed.
  Future<void> createDueRecurringTasks() async {
    final planner = _planner;
    if (planner == null) return;
    final series = <Task>[];

    Future<bool> run() async {
      final now = DateTime.now();
      // Every member would create the same tasks in a shared project.
      final shared = _getSharedProjectIds?.call() ?? {};
      for (final task in await _getTasks()) {
        if (shared.contains(task.projectId)) continue;
        var current = task;
        for (final day in planner.dueDays(task, now)) {
          final step = planner.advance(current, day, now, _uuid.v4);
          await _addTask(step.previous);
          await _relinkTask?.call(task.id, step.previous.id);
          await _updateTask(step.next);
          current = step.next;
        }
        if (!identical(current, task)) series.add(current);
      }
      return series.isNotEmpty;
    }

    try {
      await (_exclusive == null ? run() : _exclusive(run));
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
          errorMessage: tr('Could not create recurring tasks.'),
        );
      }
    }
    if (series.isEmpty || !mounted) return;
    await loadTasks();
    if (!mounted) return;
    for (final task in series.where((t) => t.reminderAt != null)) {
      _scheduleRecurringNotifications(task);
    }
  }

  /// Fields set in [draft] win over what the AI finds in [rawText].
  Future<void> addTask(
    String rawText, {
    Task? draft,
    String? projectIdOverride,
    RecurrenceRule? recurrenceRule,
  }) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return;

    state = state.copyWith(isAddingTask: true, errorMessage: null);

    final callTime = DateTime.now();
    // The user may switch projects while the AI request is running.
    final callProjectId = state.currentProjectId;
    TaskUnderstanding understanding;
    try {
      understanding = await _understandingService
          .understand(trimmed, callTime,
              vocabulary: await _vocabulary(callProjectId))
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      understanding = TaskUnderstanding(title: trimmed);
      state = state.copyWith(
        errorMessage:
            tr('AI analysis failed. The task was saved as plain text; '
                'check the AI key and internet connection.'),
      );
    }

    // Prefer explicitly passed rule over AI-detected one
    final effectiveRule = recurrenceRule ?? understanding.recurrenceRule;

    // Resolve project: override → AI match → current project
    String resolvedProjectId = projectIdOverride ?? callProjectId;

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
          final pending = _buildTask(
            understanding: understanding,
            draft: draft,
            projectId: callProjectId,
            recurrenceRule: effectiveRule,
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
      draft: draft,
      projectId: resolvedProjectId,
      recurrenceRule: effectiveRule,
    );
  }

  /// Names the AI should recognise in what the user said.
  Future<TaskVocabulary> _vocabulary(String projectId) async {
    final info = _infoFor(projectId);
    var projects = const <String>[];
    try {
      projects = [
        for (final p in await _projectRepository.getProjects()) p.name
      ];
    } catch (_) {}
    return TaskVocabulary(
      statuses: [for (final s in info.choices) s.name],
      priorities: info.priorities,
      projects: projects,
    );
  }

  TrackerInfo _infoFor(String projectId) =>
      _trackerInfo?.call(projectId) ?? TrackerInfo.local;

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

  Task _buildTask({
    required TaskUnderstanding understanding,
    required Task? draft,
    required String projectId,
    RecurrenceRule? recurrenceRule,
  }) {
    final now = DateTime.now();
    final base =
        draft ?? Task(id: '', title: '', isCompleted: false, createdAt: now);
    var task = Task(
      id: _uuid.v4(),
      title: understanding.title,
      isCompleted: base.isCompleted,
      completedAt: base.completedAt,
      createdAt: now,
      dueDate: base.dueDate ?? understanding.dueDate,
      priority: base.priority == TaskPriority.none
          ? understanding.priority
          : base.priority,
      subtasks: base.subtasks.isNotEmpty
          ? base.subtasks
          : understanding.subtasks
              .map((s) => Subtask(id: _uuid.v4(), title: s.title))
              .toList(),
      category: base.category == TaskCategory.other
          ? understanding.category
          : base.category,
      reminderAt: base.reminderAt ?? understanding.reminderAt,
      projectId: projectId,
      lastModified: now,
      description: base.description,
      status: base.status,
      assigneeIds: base.assigneeIds,
    );

    // A status from another database would not sync.
    final spoken = understanding.status?.toLowerCase();
    final named = _infoFor(projectId)
        .choices
        .where((s) => s.name.toLowerCase() == spoken)
        .firstOrNull;
    if (base.status == null && named != null) {
      task = task.copyWith(
        status: named.name,
        isCompleted: named.isDone,
        completedAt: named.isDone ? now : null,
      );
    }

    if (recurrenceRule != null && _rruleGenerator != null) {
      task = task.copyWith(
        isRecurring: true,
        rrule: _rruleGenerator.generate(recurrenceRule),
      );
      task = _planner?.start(task, now) ?? task;
    }
    return task;
  }

  Future<void> _createAndSaveTask({
    required TaskUnderstanding understanding,
    required Task? draft,
    required String projectId,
    RecurrenceRule? recurrenceRule,
  }) async {
    final task = _buildTask(
      understanding: understanding,
      draft: draft,
      projectId: projectId,
      recurrenceRule: recurrenceRule,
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
        errorMessage: tr('Failed to save task.'),
        isAddingTask: false,
      );
      return;
    }

    if (task.isRecurring && task.reminderAt != null) {
      _scheduleRecurringNotifications(task);
    } else if (task.reminderAt != null) {
      try {
        await _scheduleReminder(task);
      } catch (_) {
        state = state.copyWith(
          errorMessage: tr('Task saved, but reminder failed. '
              'Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.'),
        );
      }
    }

    unawaited(
      _calendarSync?.enqueueTask(task, SyncOperation.create).catchError((_) {}),
    );

    _syncTaskToFirestore(task);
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
    } catch (_) {
      state = state.copyWith(
        tasks: state.tasks.map((t) => t.id == task.id ? task : t).toList(),
        errorMessage: tr('Failed to update task.'),
      );
      return;
    }
    _updateReminder(updated);
  }

  /// Sets [status] on all tasks with [ids]; [done] tells if it means finished.
  Future<void> setStatus(
    Set<String> ids,
    String status, {
    required bool done,
  }) async {
    final now = DateTime.now();
    for (final id in ids) {
      final task = state.tasks.where((t) => t.id == id).firstOrNull;
      if (task == null || (task.status == status && task.isCompleted == done)) {
        continue;
      }
      var updated = task.copyWith(status: status, lastModified: now);
      if (done != task.isCompleted) {
        updated = updated.copyWith(
          isCompleted: done,
          completedAt: done ? now : null,
        );
      }
      try {
        await _updateTask(updated);
        state = state.copyWith(
          tasks: state.tasks.map((t) => t.id == id ? updated : t).toList(),
        );
        _syncTaskToFirestore(updated);
        if (done != task.isCompleted) _updateReminder(updated);
      } catch (_) {
        state = state.copyWith(errorMessage: tr('Failed to update task.'));
      }
    }
  }

  Future<void> deleteTasks(Set<String> ids) async {
    for (final id in ids) {
      final task = state.tasks.where((t) => t.id == id).firstOrNull;
      if (task != null) await deleteTask(task);
    }
  }

  Future<void> deleteTask(Task task) async {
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
        errorMessage: tr('Failed to delete task.'),
      );
      return;
    }

    try {
      await _onTaskDeleted?.call(task.id);
    } catch (_) {}

    try {
      await _reminderService.cancel(task.id);
    } catch (_) {}

    unawaited(
      _calendarSync?.enqueueTask(task, SyncOperation.delete).catchError((_) {}),
    );
    _deleteTaskFromFirestore(task.id, task.projectId);
  }

  Future<void> saveTask(
    Task task, {
    RecurrenceEditScope? editScope,
    bool recurrenceChanged = false,
  }) async {
    final now = DateTime.now();
    var updated = task.copyWith(lastModified: now);
    if (recurrenceChanged) updated = _planner?.start(updated, now) ?? updated;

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
      // Moved to another project: the old one's members lose the task.
      final oldProject =
          prev.tasks.where((t) => t.id == task.id).firstOrNull?.projectId;
      if (oldProject != null && oldProject != updated.projectId) {
        _deleteTaskFromFirestore(task.id, oldProject);
      }
    } catch (_) {
      state = prev;
      state = state.copyWith(errorMessage: tr('Could not save changes.'));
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
        if (updated.reminderAt != null) await _scheduleReminder(updated);
      }
    } catch (e) {
      if (updated.reminderAt != null) {
        state = state.copyWith(
          errorMessage: tr('Saved, but reminder failed. '
              'Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.'),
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
      description: occurrence.description,
      status: occurrence.status,
      assigneeIds: occurrence.assigneeIds,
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
      state = state.copyWith(errorMessage: tr('Could not save occurrence.'));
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
      state = state.copyWith(errorMessage: tr('Could not update subtask.'));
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

  static const _manualOrderKey = 'task_manual_order';

  /// Moves a task among [visible], the ids on screen; tasks hidden by a
  /// filter or search keep their places.
  void reorder(List<String> visible, int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= visible.length) return;
    final moved = [...visible];
    final id = moved.removeAt(oldIndex);
    moved.insert(newIndex.clamp(0, moved.length), id);
    final order = placeInOrder(state.manualOrderOfProject, moved);
    final all = {...state.manualOrder, state.currentProjectId: order};
    state = state.copyWith(manualOrder: all, sort: TaskSort.manual);
    _prefs.setString(_manualOrderKey, jsonEncode(all));
    _prefs.setString('task_sort', TaskSort.manual.name);
  }

  static Map<String, List<String>> _loadManualOrder(SharedPreferences prefs) {
    try {
      final raw = jsonDecode(prefs.getString(_manualOrderKey) ?? '{}');
      return {
        for (final e in (raw as Map<String, dynamic>).entries)
          e.key: (e.value as List<dynamic>).whereType<String>().toList(),
      };
    } catch (_) {
      return const {};
    }
  }

  static const _priorityKey = 'filter_priority';
  static const _statusKey = 'filter_status';
  static const _dueKey = 'filter_due';

  void _saveFilter(String key, Iterable<String> values) => values.isEmpty
      ? _prefs.remove(key)
      : _prefs.setStringList(key, values.toList());

  void setPriorityFilter(Set<TaskPriority> priorities) {
    _saveFilter(_priorityKey, priorities.map((p) => p.name));
    state = state.copyWith(priorityFilter: Set.unmodifiable(priorities));
  }

  void setStatusFilter(Set<String> statuses) {
    _saveFilter(_statusKey, statuses);
    state = state.copyWith(statusFilter: Set.unmodifiable(statuses));
  }

  void setDueFilter(Set<DueFilter> due) {
    _saveFilter(_dueKey, due.map((d) => d.name));
    state = state.copyWith(dueFilter: Set.unmodifiable(due));
  }

  Future<void> triggerCalendarSync() async {
    await loadTasks();
    if (!(_calendarSync?.isSyncEnabled ?? false)) return;
    await _calendarSync?.triggerFullSync();
    if (mounted) await loadTasks();
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }

  // ── Firestore sync helpers ─────────────────────────────────────────────────

  /// Every change of the list reaches the home screen widget.
  @override
  set state(TasksState value) {
    super.state = value;
    _pushWidgetCount();
  }

  int? _widgetCount;

  void _pushWidgetCount() {
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final todayEnd = todayStart.add(const Duration(days: 1));
    final count = state.tasks.where((t) {
      if (t.isCompleted) return false;
      final due = t.dueDate;
      if (due == null) return false;
      // A date without a time is stored as midnight, so include it.
      return !due.isBefore(todayStart) && due.isBefore(todayEnd);
    }).length;
    if (count == _widgetCount) return;
    _widgetCount = count;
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

  /// Saved filter values; versions before 2.1.4 stored a single string.
  static List<String> _names(SharedPreferences prefs, String key) =>
      switch (prefs.get(key)) {
        final String one => [one],
        final List<Object?> many => many.whereType<String>().toList(),
        _ => const [],
      };

  static Set<T> _byNames<T extends Enum>(
    List<T> values,
    SharedPreferences prefs,
    String key,
  ) {
    final names = _names(prefs, key);
    return {
      for (final v in values)
        if (names.contains(v.name)) v,
    };
  }
}
