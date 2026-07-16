import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/priority.dart';
import '../../domain/services/task_understanding_service.dart';

class OpenAITaskUnderstandingService implements TaskUnderstandingService {
  const OpenAITaskUnderstandingService();

  @override
  Future<TaskUnderstanding> understand(String text, DateTime now) async {
    final response = await http.post(
      Uri.parse('https://api.openai.com/v1/chat/completions'),
      headers: {
        'Authorization': 'Bearer ${AppConstants.openAiApiKey}',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': 'gpt-4o-mini',
        'max_tokens': 300,
        'response_format': {'type': 'json_object'},
        'messages': [
          {'role': 'system', 'content': _systemPrompt(now)},
          {'role': 'user', 'content': text},
        ],
      }),
    );

    if (response.statusCode != 200) {
      throw TaskUnderstandingException(
          'OpenAI ${response.statusCode}: ${response.body}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = body['choices'] as List<dynamic>;
    final message =
        (choices.first as Map<String, dynamic>)['message'] as Map<String, dynamic>;
    final content = message['content'] as String;
    return _parse(content.trim(), text);
  }

  TaskUnderstanding _parse(String jsonText, String fallbackTitle) {
    try {
      final map = jsonDecode(jsonText) as Map<String, dynamic>;

      final title = (map['title'] as String?)?.trim();
      if (title == null || title.isEmpty) throw const FormatException('empty title');

      return TaskUnderstanding(
        title: title,
        priority: _parsePriority(map['priority'] as String?),
        dueDate: _parseDueDate(map['dueDate']),
        subtasks: _parseSubtasks(map['subtasks']),
      );
    } catch (_) {
      return TaskUnderstanding(title: fallbackTitle);
    }
  }

  TaskPriority _parsePriority(String? raw) => switch (raw?.toLowerCase()) {
        'high' => TaskPriority.high,
        'medium' => TaskPriority.medium,
        'low' => TaskPriority.low,
        _ => TaskPriority.none,
      };

  DateTime? _parseDueDate(dynamic raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString());
  }

  List<SubtaskDraft> _parseSubtasks(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map((m) => SubtaskDraft(title: (m['title'] as String? ?? '').trim()))
        .where((s) => s.title.isNotEmpty)
        .toList();
  }

  String _systemPrompt(DateTime now) {
    final dateStr = now.toIso8601String().substring(0, 16);
    return '''
Extract structured task data from natural language. Current date/time: $dateStr

Return a JSON object with exactly these fields:
{
  "title": "concise task title (keep original language, remove timing/priority words)",
  "priority": "none" | "low" | "medium" | "high",
  "dueDate": null | "YYYY-MM-DDTHH:mm:ss",
  "subtasks": [] | [{"title": "item"}]
}

Rules:
- priority: high for urgent/critical/срочно; medium for important/важно; low for whenever; none otherwise
- dueDate: compute actual date from current date. No time given → use T00:00:00. No date → null.
- subtasks: if input is a list (buy milk, eggs) extract each item; title becomes the category (e.g. "Buy")
''';
  }
}
