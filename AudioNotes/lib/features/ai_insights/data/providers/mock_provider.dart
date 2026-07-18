import '../../domain/entities/ai_message.dart';
import '../../domain/services/ai_provider.dart';

class MockProvider implements AIProvider {
  const MockProvider();

  @override
  Future<String> query({
    required String systemPrompt,
    required String userMessage,
    List<AIMessage> conversationHistory = const [],
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final q = userMessage.toLowerCase();
    if (q.contains('today') || q.contains('сегодня')) {
      return 'Mock: Based on your tasks, you have items due today. Add a real API key in Settings → AI Insights to get actual insights.';
    }
    if (q.contains('overdue') || q.contains('просрочен')) {
      return 'Mock: You may have overdue tasks. Connect a real AI provider in Settings → AI Insights for accurate answers.';
    }
    if (q.contains('priorit') || q.contains('приоритет')) {
      return 'Mock: Your highest-priority tasks are shown at the top. Add an API key in Settings → AI Insights for detailed analysis.';
    }
    return 'Mock AI response. Add an OpenAI or Anthropic API key in Settings → AI Insights to get real answers about your tasks.';
  }
}
