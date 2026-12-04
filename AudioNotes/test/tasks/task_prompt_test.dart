import 'package:audio_notes/features/tasks/data/services/task_prompt.dart';
import 'package:audio_notes/features/tasks/domain/services/task_understanding_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 3, 15);

  test('the prompt names the statuses, priorities and projects to use', () {
    final prompt = taskExtractionPrompt(
      now,
      const TaskVocabulary(
        statuses: ['Не начато', 'В работе'],
        priorities: {'high': 'P1'},
        projects: ['Работа'],
      ),
    );
    expect(prompt, contains('["Не начато","В работе"]'));
    expect(prompt, contains('high = "P1"'));
    expect(prompt, contains('["Работа"]'));
    expect(prompt, contains('Thursday'));
  });

  test('without statuses the AI is told to leave status empty', () {
    expect(
      taskExtractionPrompt(now, const TaskVocabulary()),
      contains('- status: always null.'),
    );
  });
}
