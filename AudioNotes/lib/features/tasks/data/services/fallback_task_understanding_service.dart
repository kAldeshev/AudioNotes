import '../../domain/services/task_understanding_service.dart';

class FallbackTaskUnderstandingService implements TaskUnderstandingService {
  const FallbackTaskUnderstandingService();

  @override
  Future<TaskUnderstanding> understand(
    String text,
    DateTime now, {
    TaskVocabulary vocabulary = const TaskVocabulary(),
  }) async {
    return TaskUnderstanding(title: text);
  }
}
