import 'dart:async';
import 'dart:convert';

import 'package:googleapis/calendar/v3.dart' show DetailedApiRequestError;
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
import 'calendar_event_mapper.dart';
import 'google_calendar_api_service.dart';

class CalendarSyncServiceImpl implements CalendarSyncService {
  final GoogleCalendarApiService _calendarApi;
  final TaskRepository _taskRepository;
  final SyncQueueRepository _queue;
  final SharedPreferences _prefs;

  Future<void> _tail = Future.value();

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

  /// Runs one sync at a time: parallel ones created duplicate calendars.
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<void> enqueueTask(Task task, SyncOperation operation) async {
    if (!isSyncEnabled) return;
    // Without a date there is nothing to show in the calendar.
    final op = calendarSlot(task) == null ? SyncOperation.delete : operation;

    final entry = SyncQueueEntry(
      id: '${task.id}_${op.name}_${DateTime.now().millisecondsSinceEpoch}',
      taskId: task.id,
      operation: op,
      payload: jsonEncode(TaskModel.fromEntity(task).toMap()),
      createdAt: DateTime.now(),
    );

    await _queue.enqueue(entry);
    unawaited(processQueue().catchError((_) {}));
  }

  @override
  Future<void> processQueue() => _serial(() async {
        if (!isSyncEnabled) return;
        try {
          final calendarId = await _calendarApi.ensureVoiceToDoCalendar();
          await _processQueue(calendarId);
        } catch (e) {
          await _setError(e);
        }
      });

  /// Returns false if something could not be uploaded.
  Future<bool> _processQueue(String calendarId) async {
    final pending = await _queue.getPendingEntries();
    final now = DateTime.now();
    var ok = true;

    for (final entry in pending) {
      final backoffSeconds = 1 << entry.retryCount;
      final nextRetryAt =
          entry.createdAt.add(Duration(seconds: backoffSeconds));
      if (now.isBefore(nextRetryAt) && entry.retryCount > 0) continue;

      try {
        if (entry.operation == SyncOperation.delete) {
          await _handleDelete(calendarId, entry);
        } else {
          await _handleSave(calendarId, entry);
        }
        await _queue.delete(entry.id);
      } catch (e) {
        ok = false;
        await _setError(e);
        await _queue.incrementRetry(entry.id);
        if (entry.retryCount + 1 >= 5) {
          await _markTaskError(entry.taskId);
        }
      }
    }
    return ok;
  }

  Future<Task?> _findTask(String id) async =>
      (await _taskRepository.getTasks()).where((t) => t.id == id).firstOrNull;

  Future<void> _handleSave(String calendarId, SyncQueueEntry entry) async {
    // The queued copy may be older than edits or syncs made since.
    final task = await _findTask(entry.taskId);
    if (task == null || calendarSlot(task) == null) return;
    await _upload(calendarId, task);
  }

  Future<void> _upload(String calendarId, Task task) async {
    final eventId = await _calendarApi.saveEvent(calendarId, task);
    final current = await _findTask(task.id);
    if (current == null) {
      // Deleted during the upload.
      await _calendarApi.deleteEvent(calendarId, eventId);
      return;
    }
    await _taskRepository.updateTask(current.copyWith(
      calendarEventId: eventId,
      calendarSyncState: CalendarSyncState.synced,
      lastSynced: DateTime.now(),
    ));
  }

  Future<void> _handleDelete(String calendarId, SyncQueueEntry entry) async {
    // The task may have got a date again since.
    final current = await _findTask(entry.taskId);
    if (current != null && calendarSlot(current) != null) return;
    final payloadMap = jsonDecode(entry.payload) as Map<String, dynamic>? ?? {};
    final eventId = payloadMap['calendar_event_id'] as String? ??
        calendarEventIdFor(entry.taskId);
    await _calendarApi.deleteEvent(calendarId, eventId);
  }

  /// Uploads tasks that never reached the calendar: created before sync was
  /// turned on, imported from Notion or failed earlier.
  Future<bool> _uploadMissing(String calendarId) async {
    final newCalendar =
        _prefs.getString(AppConstants.calendarFilledIdKey) != calendarId;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var ok = true;

    for (final task in await _taskRepository.getTasks()) {
      if (task.calendarEventId != null && !newCalendar) continue;
      if (task.isOccurrence) continue;
      final slot = calendarSlot(task);
      if (slot == null) continue;
      if (!task.isRecurring && (task.isCompleted || slot.at.isBefore(today))) {
        continue;
      }
      try {
        await _upload(calendarId, task);
      } catch (e) {
        ok = false;
        await _setError(e);
      }
    }
    if (ok) {
      await _prefs.setString(AppConstants.calendarFilledIdKey, calendarId);
    }
    return ok;
  }

  @override
  String? get lastError => _prefs.getString(AppConstants.calendarLastErrorKey);

  Future<void> _setError(Object e) => _prefs.setString(
        AppConstants.calendarLastErrorKey,
        e is DetailedApiRequestError
            ? '${e.status}: ${e.message}'
            : '$e'.replaceFirst('Exception: ', ''),
      );

  @override
  Future<void> triggerFullSync() => _serial(() async {
        if (!isSyncEnabled) return;
        try {
          final startedAt = DateTime.now();
          final calendarId = await _calendarApi.ensureVoiceToDoCalendar();
          var ok = await _processQueue(calendarId);
          if (_syncMode == SyncMode.twoWay) {
            await _pullCalendarChanges(calendarId);
          }
          ok = await _uploadMissing(calendarId) && ok;
          await _prefs.setString(
            AppConstants.lastFullSyncKey,
            startedAt.toIso8601String(),
          );
          if (ok) await _prefs.remove(AppConstants.calendarLastErrorKey);
        } catch (e) {
          await _setError(e);
        }
      });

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
            // Keeps the link, so a task with a due date is not uploaded again.
            calendarEventId: event.id,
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
        final start = event.start;
        final day = start?.date;
        final newAt = start?.dateTime?.toLocal() ??
            (day == null ? null : DateTime(day.year, day.month, day.day));
        final byReminder = task.reminderAt != null;

        // A scheduled series moves on in the app, its event stays at the start.
        final scheduled = task.recurrenceAt != null;
        var updatedTask = task.copyWith(
          title: newTitle,
          reminderAt: scheduled || !byReminder || newAt == null
              ? task.reminderAt
              : newAt,
          dueDate:
              scheduled || byReminder || newAt == null ? task.dueDate : newAt,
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
}
