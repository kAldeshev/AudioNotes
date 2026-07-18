import '../entities/ai_message.dart';

abstract class AIProvider {
  Future<String> query({
    required String systemPrompt,
    required String userMessage,
    List<AIMessage> conversationHistory = const [],
  });
}
