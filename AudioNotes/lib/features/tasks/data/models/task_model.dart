import 'dart:convert';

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
      created_at INTEGER NOT NULL,
      due_date INTEGER,
      priority TEXT NOT NULL DEFAULT 'none',
      subtasks TEXT NOT NULL DEFAULT '[]',
      category TEXT NOT NULL DEFAULT 'other',
      reminder_at INTEGER,
      project_id TEXT NOT NULL DEFAULT 'inbox'
    )
  ''';

  final String id;
  final String title;
  final bool isCompleted;
  final DateTime createdAt;
  final DateTime? dueDate;
  final TaskPriority priority;
  final List<Subtask> subtasks;
  final TaskCategory category;
  final DateTime? reminderAt;
  final String projectId;

  const TaskModel({
    required this.id,
    required this.title,
    required this.isCompleted,
    required this.createdAt,
    this.dueDate,
    this.priority = TaskPriority.none,
    this.subtasks = const [],
    this.category = TaskCategory.other,
    this.reminderAt,
    this.projectId = AppConstants.inboxProjectId,
  });

  factory TaskModel.fromMap(Map<String, dynamic> map) {
    return TaskModel(
      id: map['id'] as String,
      title: map['title'] as String,
      isCompleted: (map['is_completed'] as int) == 1,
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
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'is_completed': isCompleted ? 1 : 0,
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
      };

  factory TaskModel.fromEntity(Task task) => TaskModel(
        id: task.id,
        title: task.title,
        isCompleted: task.isCompleted,
        createdAt: task.createdAt,
        dueDate: task.dueDate,
        priority: task.priority,
        subtasks: task.subtasks,
        category: task.category,
        reminderAt: task.reminderAt,
        projectId: task.projectId,
      );

  Task toEntity() => Task(
        id: id,
        title: title,
        isCompleted: isCompleted,
        createdAt: createdAt,
        dueDate: dueDate,
        priority: priority,
        subtasks: subtasks,
        category: category,
        reminderAt: reminderAt,
        projectId: projectId,
      );

  static TaskPriority _priorityFrom(String name) {
    try {
      return TaskPriority.values.firstWhere((p) => p.name == name);
    } catch (_) {
      return TaskPriority.none;
    }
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
}
