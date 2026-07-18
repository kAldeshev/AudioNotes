import 'dart:convert';

import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';

class TaskContextBuilder {
  static String build(
    List<Task> tasks,
    List<Project> projects,
    String query,
    DateTime now,
  ) {
    final projectNameById = {for (final p in projects) p.id: p.name};
    final filtered = _filterTasks(tasks, query, now);

    final projectStats = <Map<String, dynamic>>[];
    for (final project in projects) {
      final projectTasks =
          tasks.where((t) => t.projectId == project.id).toList();
      projectStats.add({
        'name': project.name,
        'open': projectTasks.where((t) => !t.isCompleted).length,
        'total': projectTasks.length,
      });
    }

    final taskMaps = filtered.map((t) {
      final map = <String, dynamic>{
        'title': t.title,
        'project': projectNameById[t.projectId] ?? t.projectId,
        'priority': t.priority.name,
        'category': t.category.name,
        'completed': t.isCompleted,
        'is_recurring': t.isRecurring,
      };
      if (t.dueDate != null) {
        map['due'] = t.dueDate!.toIso8601String().substring(0, 10);
      }
      if (t.reminderAt != null) {
        map['reminder'] = t.reminderAt!.toIso8601String().substring(0, 16);
      }
      if (t.subtasks.isNotEmpty) {
        map['subtasks'] = t.subtasks.map((s) => s.title).toList();
      }
      return map;
    }).toList();

    final payload = {
      'current_date': now.toIso8601String().substring(0, 10),
      'current_time':
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      'projects': projectStats,
      'tasks': taskMaps,
    };

    return jsonEncode(payload);
  }

  static List<Task> _filterTasks(List<Task> tasks, String query, DateTime now) {
    final q = query.toLowerCase();
    final today = DateTime(now.year, now.month, now.day);
    final weekEnd = today.add(const Duration(days: 7));

    if (q.contains('today') || q.contains('сегодня')) {
      return tasks
          .where((t) =>
              t.dueDate != null &&
              DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day)
                  .isAtSameMomentAs(today))
          .toList();
    }
    if (q.contains('overdue') || q.contains('просрочен')) {
      return tasks
          .where((t) =>
              !t.isCompleted && t.dueDate != null && t.dueDate!.isBefore(today))
          .toList();
    }
    if (q.contains('week') || q.contains('неделя') || q.contains('недел')) {
      return tasks
          .where((t) =>
              t.dueDate != null &&
              !t.dueDate!.isBefore(today) &&
              t.dueDate!.isBefore(weekEnd))
          .toList();
    }
    if (q.contains('complet') ||
        q.contains('done') ||
        q.contains('выполнен') ||
        q.contains('завершен')) {
      return tasks.where((t) => t.isCompleted).toList();
    }
    // Default: all tasks (cap at 100 to keep context reasonable)
    return tasks.take(100).toList();
  }
}
