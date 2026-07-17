import '../../../../core/recurrence/domain/entities/recurrence_rule.dart';
import '../entities/priority.dart';
import '../entities/task_category.dart';

class SubtaskDraft {
  final String title;
  const SubtaskDraft({required this.title});
}

class TaskUnderstanding {
  final String title;
  final TaskPriority priority;
  final DateTime? dueDate;
  final List<SubtaskDraft> subtasks;
  final TaskCategory category;
  final DateTime? reminderAt;
  final String? projectName;
  final RecurrenceRule? recurrenceRule;

  const TaskUnderstanding({
    required this.title,
    this.priority = TaskPriority.none,
    this.dueDate,
    this.subtasks = const [],
    this.category = TaskCategory.other,
    this.reminderAt,
    this.projectName,
    this.recurrenceRule,
  });
}

class TaskUnderstandingException implements Exception {
  final String message;
  const TaskUnderstandingException(this.message);
  @override
  String toString() => 'TaskUnderstandingException: $message';
}

abstract class TaskUnderstandingService {
  Future<TaskUnderstanding> understand(String text, DateTime now);
}
