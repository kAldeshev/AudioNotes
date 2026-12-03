import 'package:equatable/equatable.dart';

import '../../../../core/calendar/domain/entities/calendar_sync_state.dart';
import '../../../../core/constants/app_constants.dart';
import 'priority.dart';
import 'subtask.dart';
import 'task_category.dart';

class Task extends Equatable {
  final String id;
  final String title;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime? dueDate;
  final TaskPriority priority;
  final List<Subtask> subtasks;
  final TaskCategory category;
  final DateTime? reminderAt;
  final String projectId;
  final String? calendarEventId;
  final CalendarSyncState calendarSyncState;
  final DateTime lastModified;
  final DateTime? lastSynced;

  // Recurrence fields
  final bool isRecurring;
  final String? rrule;
  final List<DateTime> recurrenceExceptions;
  final String? parentRecurringTaskId;
  final DateTime? occurrenceDate;
  final bool isOccurrence;

  /// Date of the latest created instance of a recurring task.
  final DateTime? recurrenceAt;

  final String description;

  /// Status name in the linked Notion database; null means not chosen.
  final String? status;

  /// Notion user ids; null means not chosen, so the default applies.
  final List<String>? assigneeIds;

  Task({
    required this.id,
    required this.title,
    required this.isCompleted,
    this.completedAt,
    required this.createdAt,
    this.dueDate,
    this.priority = TaskPriority.none,
    this.subtasks = const [],
    this.category = TaskCategory.other,
    this.reminderAt,
    this.projectId = AppConstants.inboxProjectId,
    this.calendarEventId,
    this.calendarSyncState = CalendarSyncState.noCalendarEvent,
    DateTime? lastModified,
    this.lastSynced,
    this.isRecurring = false,
    this.rrule,
    this.recurrenceExceptions = const [],
    this.parentRecurringTaskId,
    this.occurrenceDate,
    this.isOccurrence = false,
    this.recurrenceAt,
    this.description = '',
    this.status,
    this.assigneeIds,
  }) : lastModified = lastModified ?? DateTime.fromMillisecondsSinceEpoch(0);

  // Sentinel: distinguishes "not passed" from "explicitly null" for nullable fields.
  static const Object _keep = Object();

  Task copyWith({
    String? id,
    String? title,
    bool? isCompleted,
    Object? completedAt = _keep,
    DateTime? createdAt,
    Object? dueDate = _keep,
    TaskPriority? priority,
    List<Subtask>? subtasks,
    TaskCategory? category,
    Object? reminderAt = _keep,
    String? projectId,
    Object? calendarEventId = _keep,
    CalendarSyncState? calendarSyncState,
    DateTime? lastModified,
    Object? lastSynced = _keep,
    bool? isRecurring,
    Object? rrule = _keep,
    List<DateTime>? recurrenceExceptions,
    Object? parentRecurringTaskId = _keep,
    Object? occurrenceDate = _keep,
    bool? isOccurrence,
    Object? recurrenceAt = _keep,
    String? description,
    Object? status = _keep,
    Object? assigneeIds = _keep,
  }) =>
      Task(
        id: id ?? this.id,
        title: title ?? this.title,
        isCompleted: isCompleted ?? this.isCompleted,
        completedAt: identical(completedAt, _keep)
            ? this.completedAt
            : completedAt as DateTime?,
        createdAt: createdAt ?? this.createdAt,
        dueDate:
            identical(dueDate, _keep) ? this.dueDate : dueDate as DateTime?,
        priority: priority ?? this.priority,
        subtasks: subtasks ?? this.subtasks,
        category: category ?? this.category,
        reminderAt: identical(reminderAt, _keep)
            ? this.reminderAt
            : reminderAt as DateTime?,
        projectId: projectId ?? this.projectId,
        calendarEventId: identical(calendarEventId, _keep)
            ? this.calendarEventId
            : calendarEventId as String?,
        calendarSyncState: calendarSyncState ?? this.calendarSyncState,
        lastModified: lastModified ?? this.lastModified,
        lastSynced: identical(lastSynced, _keep)
            ? this.lastSynced
            : lastSynced as DateTime?,
        isRecurring: isRecurring ?? this.isRecurring,
        rrule: identical(rrule, _keep) ? this.rrule : rrule as String?,
        recurrenceExceptions: recurrenceExceptions ?? this.recurrenceExceptions,
        parentRecurringTaskId: identical(parentRecurringTaskId, _keep)
            ? this.parentRecurringTaskId
            : parentRecurringTaskId as String?,
        occurrenceDate: identical(occurrenceDate, _keep)
            ? this.occurrenceDate
            : occurrenceDate as DateTime?,
        isOccurrence: isOccurrence ?? this.isOccurrence,
        recurrenceAt: identical(recurrenceAt, _keep)
            ? this.recurrenceAt
            : recurrenceAt as DateTime?,
        description: description ?? this.description,
        status: identical(status, _keep) ? this.status : status as String?,
        assigneeIds: identical(assigneeIds, _keep)
            ? this.assigneeIds
            : assigneeIds as List<String>?,
      );

  @override
  List<Object?> get props => [
        id,
        title,
        isCompleted,
        completedAt,
        createdAt,
        dueDate,
        priority,
        subtasks,
        category,
        reminderAt,
        projectId,
        calendarEventId,
        calendarSyncState,
        lastModified,
        lastSynced,
        isRecurring,
        rrule,
        recurrenceExceptions,
        parentRecurringTaskId,
        occurrenceDate,
        isOccurrence,
        recurrenceAt,
        description,
        status,
        assigneeIds,
      ];

  @override
  String toString() =>
      'Task(id: $id, title: $title, priority: ${priority.name}, category: ${category.name}, projectId: $projectId, isRecurring: $isRecurring)';
}
