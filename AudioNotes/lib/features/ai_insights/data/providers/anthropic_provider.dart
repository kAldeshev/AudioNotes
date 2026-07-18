import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/ai_message.dart';
import '../../domain/services/ai_provider.dart';

class AnthropicProvider implements AIProvider {
  const AnthropicProvider({required this.apiKey, required this.model});

  final String apiKey;
  final String model;

  @override
  Future<String> query({
    required String systemPrompt,
    required String userMessage,
    List<AIMessage> conversationHistory = const [],
  }) async {
    final messages = <Map<String, String>>[
      ...conversationHistory.map((m) => {
            'role': m.role == AIRole.user ? 'user' : 'assistant',
            'content': m.content,
          }),
      {'role': 'user', 'content': userMessage},
    ];

    final response = await http
        .post(
          Uri.parse('https://api.anthropic.com/v1/messages'),
          headers: {
            'x-api-key': apiKey,
            'anthropic-version': '2023-06-01',
            'content-type': 'application/json',
          },
          body: jsonEncode({
            'model': model,
            'max_tokens': 1024,
            'system': systemPrompt,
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
      throw Exception('Anthropic ${response.statusCode}: ${response.body}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final contentList = body['content'] as List<dynamic>;
    final text = (contentList.first as Map<String, dynamic>)['text'] as String?;
    if (text == null || text.trim().isEmpty) {
      throw Exception('No response received. Please try again.');
    }
    return text.trim();
  }
}
