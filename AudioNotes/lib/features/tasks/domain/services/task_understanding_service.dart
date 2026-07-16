import '../entities/priority.dart';

class SubtaskDraft {
  final String title;
  const SubtaskDraft({required this.title});
}

class TaskUnderstanding {
  final String title;
  final TaskPriority priority;
  final DateTime? dueDate;
  final List<SubtaskDraft> subtasks;

  const TaskUnderstanding({
    required this.title,
    this.priority = TaskPriority.none,
    this.dueDate,
    this.subtasks = const [],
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
