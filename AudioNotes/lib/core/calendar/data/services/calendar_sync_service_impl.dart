import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/calendar/domain/entities/calendar_sync_state.dart';
import '../../../../core/calendar/domain/entities/sync_mode.dart';
import '../../../../core/calendar/domain/entities/sync_queue_entry.dart';
import '../../../../core/calendar/domain/repositories/sync_queue_repository.dart';
import '../../../../core/calendar/domain/services/calendar_sync_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/recurrence/domain/services/rrule_local_parts.dart';
import '../../../../features/tasks/data/models/task_model.dart';
import '../../../../features/tasks/domain/entities/task.dart';
import '../../../../features/tasks/domain/repositories/task_repository.dart';
import 'google_calendar_api_service.dart';

class CalendarSyncServiceImpl implements CalendarSyncService {
  final GoogleCalendarApiService _calendarApi;
  final TaskRepository _taskRepository;
  final SyncQueueRepository _queue;
  final SharedPreferences _prefs;

  bool _isProcessing = false;

  CalendarSyncServiceImpl({
    required GoogleCalendarApiService calendarApiService,
    required TaskRepository taskRepository,
    required SyncQueueRepository syncQueueRepository,
    required SharedPreferences prefs,
  })  : _calendarApi = calendarApiService,
        _taskRepository = taskRepository,
        _queue = syncQueueRepository,
        _prefs = prefs;

  @override
  bool get isSyncEnabled =>
      _prefs.getBool(AppConstants.calendarSyncEnabledKey) ?? false;

  SyncMode get _syncMode =>
      SyncMode.fromString(_prefs.getString(AppConstants.calendarSyncModeKey));

  @override
  Future<void> enqueueTask(Task task, SyncOperation operation) async {
    if (!isSyncEnabled) return;
    if (operation != SyncOperation.delete && task.reminderAt == null) return;

    final entry = SyncQueueEntry(
      id: '${task.id}_${operation.name}_${DateTime.now().millisecondsSinceEpoch}',
      taskId: task.id,
      operation: operation,
      payload: jsonEncode(TaskModel.fromEntity(task).toMap()),
      createdAt: DateTime.now(),
    );

    await _queue.enqueue(entry);
    unawaited(processQueue().catchError((_) {}));
  }

  @override
  Future<void> processQueue() async {
    if (_isProcessing || !isSyncEnabled) return;
    _isProcessing = true;

    try {
      final calendarId = await _calendarApi.ensureVoiceToDoCalendar();
      if (calendarId == null) return;

      final pending = await _queue.getPendingEntries();
      final now = DateTime.now();

      for (final entry in pending) {
        final backoffSeconds = 1 << entry.retryCount;
        final nextRetryAt =
            entry.createdAt.add(Duration(seconds: backoffSeconds));
        if (now.isBefore(nextRetryAt) && entry.retryCount > 0) continue;

        bool success = false;

        try {
          switch (entry.operation) {
            case SyncOperation.create:
              success = await _handleCreate(calendarId, entry);
            case SyncOperation.update:
              success = await _handleUpdate(calendarId, entry);
            case SyncOperation.delete:
              success = await _handleDelete(calendarId, entry);
          }
        } catch (_) {
          success = false;
        }

        if (success) {
          await _queue.delete(entry.id);
        } else {
          await _queue.incrementRetry(entry.id);
          if (entry.retryCount + 1 >= 5) {
            await _markTaskError(entry.taskId);
          }
        }
      }
    } finally {
      _isProcessing = false;
    }
  }

  Future<bool> _handleCreate(String calendarId, SyncQueueEntry entry) async {
    final task = _taskFromPayload(entry.payload);
    if (task == null) return true;

    final eventId = await _calendarApi.createEvent(calendarId, task);
    if (eventId == null) return false;

    // The queued copy may be older than edits or syncs made since.
    final current = (await _taskRepository.getTasks())
        .where((t) => t.id == task.id)
        .firstOrNull;
    if (current == null) return true;
    await _taskRepository.updateTask(current.copyWith(
      calendarEventId: eventId,
      calendarSyncState: CalendarSyncState.synced,
      lastSynced: DateTime.now(),
    ));
    return true;
  }

  Future<bool> _handleUpdate(String calendarId, SyncQueueEntry entry) async {
    final task = _taskFromPayload(entry.payload);
    if (task == null) return true;

    final tasks = await _taskRepository.getTasks();
    final current = tasks.where((t) => t.id == entry.taskId).firstOrNull;
    final eventId = current?.calendarEventId ?? task.calendarEventId;

    bool success;
    if (eventId != null) {
      success = await _calendarApi.updateEvent(calendarId, eventId, task);
    } else {
      final newEventId = await _calendarApi.createEvent(calendarId, task);
      success = newEventId != null;
      if (success && current != null) {
        await _taskRepository.updateTask(
          current.copyWith(
            calendarEventId: newEventId,
            calendarSyncState: CalendarSyncState.synced,
            lastSynced: DateTime.now(),
          ),
        );
      }
      return success;
    }

    if (success && current != null) {
      await _taskRepository.updateTask(
        current.copyWith(
          calendarSyncState: CalendarSyncState.synced,
          lastSynced: DateTime.now(),
        ),
      );
    }
    return success;
  }

  Future<bool> _handleDelete(String calendarId, SyncQueueEntry entry) async {
    final payloadMap = jsonDecode(entry.payload) as Map<String, dynamic>? ?? {};
    final eventId = payloadMap['calendar_event_id'] as String?;
    if (eventId == null) return true;
    return _calendarApi.deleteEvent(calendarId, eventId);
  }

  @override
  Future<void> triggerFullSync() async {
    await processQueue();

    if (_syncMode == SyncMode.twoWay) {
      final calendarId = await _calendarApi.ensureVoiceToDoCalendar();
      if (calendarId != null) {
        await _pullCalendarChanges(calendarId);
      }
    }

    await _prefs.setString(
      AppConstants.lastFullSyncKey,
      DateTime.now().toIso8601String(),
    );
  }

  Future<void> _pullCalendarChanges(String calendarId) async {
    final lastSyncStr = _prefs.getString(AppConstants.lastFullSyncKey);
    final updatedMin =
        lastSyncStr != null ? DateTime.tryParse(lastSyncStr) : null;

    final events = await _calendarApi.fetchAppEvents(
      calendarId,
      updatedMin: updatedMin,
    );

    final tasks = await _taskRepository.getTasks();
    final taskMap = {for (final t in tasks) t.id: t};

    for (final event in events) {
      final taskId = event.extendedProperties?.private?['taskId'];
      if (taskId == null) continue;

      final task = taskMap[taskId];
      if (task == null) continue;

      if (event.status == 'cancelled') {
        await _taskRepository.updateTask(
          task.copyWith(
            calendarEventId: null,
            calendarSyncState: CalendarSyncState.noCalendarEvent,
            reminderAt: null,
          ),
        );
        continue;
      }

      final eventUpdated = event.updated;
      if (eventUpdated == null) continue;

      if (eventUpdated.isAfter(task.lastModified)) {
        final newTitle =
            event.summary?.isNotEmpty == true ? event.summary! : task.title;
        final newReminderAt = event.start?.dateTime;

        // A scheduled series moves on in the app, its event stays at the start.
        final scheduled = task.recurrenceAt != null;
        var updatedTask = task.copyWith(
          title: newTitle,
          reminderAt:
              scheduled ? task.reminderAt : newReminderAt ?? task.reminderAt,
          calendarSyncState: CalendarSyncState.synced,
          lastSynced: DateTime.now(),
        );

        // Pull RRULE changes from the calendar event
        final eventRrule = event.recurrence
            ?.where((r) => r.startsWith('RRULE:'))
            .map((r) => r.substring(6))
            .firstOrNull;
        if (eventRrule != null &&
            !scheduled &&
            eventRrule != stripLocalRRuleParts(task.rrule ?? '')) {
          updatedTask = updatedTask.copyWith(
            isRecurring: true,
            rrule: eventRrule,
          );
        }

        await _taskRepository.updateTask(updatedTask);
      }
    }
  }

  Future<void> _markTaskError(String taskId) async {
    try {
      final tasks = await _taskRepository.getTasks();
      final task = tasks.where((t) => t.id == taskId).firstOrNull;
      if (task == null) return;
      await _taskRepository.updateTask(
        task.copyWith(calendarSyncState: CalendarSyncState.error),
      );
    } catch (_) {}
  }

  Task? _taskFromPayload(String payload) {
    try {
      final map = jsonDecode(payload) as Map<String, dynamic>;
      return TaskModel.fromMap(map).toEntity();
    } catch (_) {
      return null;
    }
  }
}
