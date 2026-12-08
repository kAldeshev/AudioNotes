import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/ai_message.dart';
import '../../domain/services/ai_provider.dart';

class OpenAIProvider implements AIProvider {
  const OpenAIProvider({
    required this.apiKey,
    required this.model,
    this.baseUrl = 'https://api.openai.com/v1',
    this.name = 'OpenAI',
  });

  final String apiKey;
  final String model;

  /// Any OpenAI-compatible API, such as NVIDIA's.
  final String baseUrl;
  final String name;

  @override
  Future<String> query({
    required String systemPrompt,
    required String userMessage,
    List<AIMessage> conversationHistory = const [],
  }) async {
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
      ...conversationHistory.map((m) => {
            'role': m.role == AIRole.user ? 'user' : 'assistant',
            'content': m.content,
          }),
      {'role': 'user', 'content': userMessage},
    ];

    final response = await http
        .post(
          Uri.parse('$baseUrl/chat/completions'),
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'model': model,
            'max_tokens': 1024,
            'messages': messages,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 401) {
      throw Exception('Invalid API key. Check Settings → AI Insights.');
    }
    if (response.statusCode == 429) {
      throw Exception('Rate limit reached. Please wait a moment.');
    }
    if (response.statusCode >= 500) {
      throw Exception('AI service unavailable. Please try again.');
    }
    if (response.statusCode != 200) {
      throw Exception('$name ${response.statusCode}: ${response.body}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = body['choices'] as List<dynamic>;
    final message = (choices.first as Map<String, dynamic>)['message']
        as Map<String, dynamic>;
    final content = message['content'] as String?;
    if (content == null || content.trim().isEmpty) {
      throw Exception('No response received. Please try again.');
    }
    return content.trim();
  }
}
