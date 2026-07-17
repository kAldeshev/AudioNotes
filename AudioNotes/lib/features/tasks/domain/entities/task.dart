import 'package:equatable/equatable.dart';

import '../../../../core/constants/app_constants.dart';
import 'priority.dart';
import 'subtask.dart';
import 'task_category.dart';

class Task extends Equatable {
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

  const Task({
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

  // Sentinel: distinguishes "not passed" from "explicitly null" for nullable fields.
  static const Object _keep = Object();

  Task copyWith({
    String? id,
    String? title,
    bool? isCompleted,
    DateTime? createdAt,
    Object? dueDate = _keep,
    TaskPriority? priority,
    List<Subtask>? subtasks,
    TaskCategory? category,
    Object? reminderAt = _keep,
    String? projectId,
  }) =>
      Task(
        id: id ?? this.id,
        title: title ?? this.title,
        isCompleted: isCompleted ?? this.isCompleted,
        createdAt: createdAt ?? this.createdAt,
        dueDate: identical(dueDate, _keep) ? this.dueDate : dueDate as DateTime?,
        priority: priority ?? this.priority,
        subtasks: subtasks ?? this.subtasks,
        category: category ?? this.category,
        reminderAt:
            identical(reminderAt, _keep) ? this.reminderAt : reminderAt as DateTime?,
        projectId: projectId ?? this.projectId,
      );

  @override
  List<Object?> get props => [
        id,
        title,
        isCompleted,
        createdAt,
        dueDate,
        priority,
        subtasks,
        category,
        reminderAt,
        projectId,
      ];

  @override
  String toString() =>
      'Task(id: $id, title: $title, priority: ${priority.name}, category: ${category.name}, projectId: $projectId)';
}
