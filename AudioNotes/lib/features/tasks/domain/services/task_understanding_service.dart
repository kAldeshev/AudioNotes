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

  /// A status the user named; one of [TaskVocabulary.statuses].
  final String? status;

  const TaskUnderstanding({
    required this.title,
    this.priority = TaskPriority.none,
    this.dueDate,
    this.subtasks = const [],
    this.category = TaskCategory.other,
    this.reminderAt,
    this.projectName,
    this.recurrenceRule,
    this.status,
  });
}

class TaskUnderstandingException implements Exception {
  final String message;
  const TaskUnderstandingException(this.message);
  @override
  String toString() => 'TaskUnderstandingException: $message';
}

/// Names the AI should recognise: they come from the projects and the
/// project's Notion database.
class TaskVocabulary {
  const TaskVocabulary({
    this.statuses = const [],
    this.priorities = const {},
    this.projects = const [],
  });

  final List<String> statuses;

  /// Labels of the priorities, keyed by "high", "medium" and "low".
  final Map<String, String> priorities;
  final List<String> projects;
}

abstract class TaskUnderstandingService {
  Future<TaskUnderstanding> understand(
    String text,
    DateTime now, {
    TaskVocabulary vocabulary = const TaskVocabulary(),
  });
}
