import 'dart:convert';

import '../../../../core/calendar/domain/entities/calendar_sync_state.dart';
import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/subtask.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_category.dart';

class TaskModel {
  static const String tableName = 'tasks';

  static const String createTableSQL = '''
    CREATE TABLE $tableName (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      is_completed INTEGER NOT NULL DEFAULT 0,
      completed_at INTEGER,
      created_at INTEGER NOT NULL,
      due_date INTEGER,
      priority TEXT NOT NULL DEFAULT 'none',
      subtasks TEXT NOT NULL DEFAULT '[]',
      category TEXT NOT NULL DEFAULT 'other',
      reminder_at INTEGER,
      project_id TEXT NOT NULL DEFAULT 'inbox',
      calendar_event_id TEXT,
      calendar_sync_state TEXT NOT NULL DEFAULT 'noCalendarEvent',
      last_modified INTEGER NOT NULL DEFAULT 0,
      last_synced INTEGER,
      is_recurring INTEGER NOT NULL DEFAULT 0,
      rrule TEXT,
      recurrence_exceptions TEXT NOT NULL DEFAULT '[]',
      parent_recurring_task_id TEXT,
      occurrence_date INTEGER,
      is_occurrence INTEGER NOT NULL DEFAULT 0,
      recurrence_at INTEGER,
      description TEXT NOT NULL DEFAULT '',
      status TEXT,
      assignee_ids TEXT
    )
  ''';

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
  final bool isRecurring;
  final String? rrule;
  final List<DateTime> recurrenceExceptions;
  final String? parentRecurringTaskId;
  final DateTime? occurrenceDate;
  final bool isOccurrence;
  final DateTime? recurrenceAt;
  final String description;
  final String? status;
  final List<String>? assigneeIds;

  TaskModel({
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

  factory TaskModel.fromMap(Map<String, dynamic> map) {
    return TaskModel(
      id: map['id'] as String,
      title: map['title'] as String,
      isCompleted: (map['is_completed'] as int) == 1,
      completedAt: _completedAtFrom(map),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      dueDate: map['due_date'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['due_date'] as int)
          : null,
      priority: _priorityFrom(map['priority'] as String? ?? 'none'),
      subtasks: _subtasksFrom(map['subtasks'] as String? ?? '[]'),
      category: TaskCategory.fromString(map['category'] as String?),
      reminderAt: map['reminder_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['reminder_at'] as int)
          : null,
      projectId: map['project_id'] as String? ?? AppConstants.inboxProjectId,
      calendarEventId: map['calendar_event_id'] as String?,
      calendarSyncState:
          CalendarSyncState.fromString(map['calendar_sync_state'] as String?),
      lastModified: map['last_modified'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['last_modified'] as int)
          : DateTime.fromMillisecondsSinceEpoch(0),
      lastSynced: map['last_synced'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['last_synced'] as int)
          : null,
      isRecurring: (map['is_recurring'] as int? ?? 0) == 1,
      rrule: map['rrule'] as String?,
      recurrenceExceptions:
          _exceptionsFrom(map['recurrence_exceptions'] as String? ?? '[]'),
      parentRecurringTaskId: map['parent_recurring_task_id'] as String?,
      occurrenceDate: map['occurrence_date'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['occurrence_date'] as int)
          : null,
      isOccurrence: (map['is_occurrence'] as int? ?? 0) == 1,
      recurrenceAt: map['recurrence_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['recurrence_at'] as int)
          : null,
      description: map['description'] as String? ?? '',
      status: map['status'] as String?,
      assigneeIds: _assigneesFrom(map['assignee_ids'] as String?),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'is_completed': isCompleted ? 1 : 0,
        'completed_at': completedAt?.millisecondsSinceEpoch,
        'created_at': createdAt.millisecondsSinceEpoch,
        'due_date': dueDate?.millisecondsSinceEpoch,
        'priority': priority.name,
        'subtasks': jsonEncode(subtasks
            .map((s) => {
                  'id': s.id,
                  'title': s.title,
                  'is_completed': s.isCompleted ? 1 : 0,
                })
            .toList()),
        'category': category.name,
        'reminder_at': reminderAt?.millisecondsSinceEpoch,
        'project_id': projectId,
        'calendar_event_id': calendarEventId,
        'calendar_sync_state': calendarSyncState.name,
        'last_modified': lastModified.millisecondsSinceEpoch,
        'last_synced': lastSynced?.millisecondsSinceEpoch,
        'is_recurring': isRecurring ? 1 : 0,
        'rrule': rrule,
        'recurrence_exceptions': jsonEncode(
            recurrenceExceptions.map((d) => d.millisecondsSinceEpoch).toList()),
        'parent_recurring_task_id': parentRecurringTaskId,
        'occurrence_date': occurrenceDate?.millisecondsSinceEpoch,
        'is_occurrence': isOccurrence ? 1 : 0,
        'recurrence_at': recurrenceAt?.millisecondsSinceEpoch,
        'description': description,
        'status': status,
        'assignee_ids': assigneeIds == null ? null : jsonEncode(assigneeIds),
      };

  factory TaskModel.fromEntity(Task task) => TaskModel(
        id: task.id,
        title: task.title,
        isCompleted: task.isCompleted,
        completedAt: task.completedAt,
        createdAt: task.createdAt,
        dueDate: task.dueDate,
        priority: task.priority,
        subtasks: task.subtasks,
        category: task.category,
        reminderAt: task.reminderAt,
        projectId: task.projectId,
        calendarEventId: task.calendarEventId,
        calendarSyncState: task.calendarSyncState,
        lastModified: task.lastModified,
        lastSynced: task.lastSynced,
        isRecurring: task.isRecurring,
        rrule: task.rrule,
        recurrenceExceptions: task.recurrenceExceptions,
        parentRecurringTaskId: task.parentRecurringTaskId,
        occurrenceDate: task.occurrenceDate,
        isOccurrence: task.isOccurrence,
        recurrenceAt: task.recurrenceAt,
        description: task.description,
        status: task.status,
        assigneeIds: task.assigneeIds,
      );

  Task toEntity() => Task(
        id: id,
        title: title,
        isCompleted: isCompleted,
        completedAt: completedAt,
        createdAt: createdAt,
        dueDate: dueDate,
        priority: priority,
        subtasks: subtasks,
        category: category,
        reminderAt: reminderAt,
        projectId: projectId,
        calendarEventId: calendarEventId,
        calendarSyncState: calendarSyncState,
        lastModified: lastModified,
        lastSynced: lastSynced,
        isRecurring: isRecurring,
        rrule: rrule,
        recurrenceExceptions: recurrenceExceptions,
        parentRecurringTaskId: parentRecurringTaskId,
        occurrenceDate: occurrenceDate,
        isOccurrence: isOccurrence,
        recurrenceAt: recurrenceAt,
        description: description,
        status: status,
        assigneeIds: assigneeIds,
      );

  static TaskPriority _priorityFrom(String name) {
    try {
      return TaskPriority.values.firstWhere((p) => p.name == name);
    } catch (_) {
      return TaskPriority.none;
    }
  }

  static DateTime? _completedAtFrom(Map<String, dynamic> map) {
    final completedAt = map['completed_at'] as int?;
    if (completedAt != null) {
      return DateTime.fromMillisecondsSinceEpoch(completedAt);
    }
    if ((map['is_completed'] as int? ?? 0) != 1) return null;

    final lastModified = map['last_modified'] as int? ?? 0;
    final fallback = lastModified > 0
        ? lastModified
        : map['created_at'] as int;
    return DateTime.fromMillisecondsSinceEpoch(fallback);
  }

  static List<Subtask> _subtasksFrom(String json) {
    try {
      final raw = jsonDecode(json) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map((m) => Subtask(
                id: m['id'] as String? ?? '',
                title: m['title'] as String? ?? '',
                isCompleted: (m['is_completed'] as int? ?? 0) == 1,
              ))
          .where((s) => s.id.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static List<String>? _assigneesFrom(String? json) {
    if (json == null) return null;
    try {
      return (jsonDecode(json) as List<dynamic>).cast<String>().toList();
    } catch (_) {
      return null;
    }
  }

  static List<DateTime> _exceptionsFrom(String json) {
    try {
      final raw = jsonDecode(json) as List<dynamic>;
      return raw
          .whereType<int>()
          .map(DateTime.fromMillisecondsSinceEpoch)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
