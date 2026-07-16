import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/priority.dart';
import '../../domain/services/task_understanding_service.dart';

class ClaudeTaskUnderstandingService implements TaskUnderstandingService {
  const ClaudeTaskUnderstandingService();

  @override
  Future<TaskUnderstanding> understand(String text, DateTime now) async {
    final response = await http.post(
      Uri.parse('https://api.anthropic.com/v1/messages'),
      headers: {
        'x-api-key': AppConstants.anthropicApiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'model': 'claude-haiku-4-5-20251001',
        'max_tokens': 300,
        'system': _systemPrompt(now),
        'messages': [
          {'role': 'user', 'content': text},
        ],
      }),
    );

    if (response.statusCode != 200) {
      throw TaskUnderstandingException(
          'API ${response.statusCode}: ${response.body}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final contentList = body['content'] as List<dynamic>;
    final rawText = (contentList.first as Map<String, dynamic>)['text'] as String;
    return _parse(rawText.trim(), text);
  }

  TaskUnderstanding _parse(String rawText, String fallbackTitle) {
    try {
      final match = RegExp(r'\{[\s\S]*\}').firstMatch(rawText);
      if (match == null) throw const FormatException('no JSON object');

      final map = jsonDecode(match.group(0)!) as Map<String, dynamic>;

      final title = (map['title'] as String?)?.trim();
      if (title == null || title.isEmpty) throw const FormatException('empty title');

      final priority = _parsePriority(map['priority'] as String?);
      final dueDate = _parseDueDate(map['dueDate']);
      final subtasks = _parseSubtasks(map['subtasks']);

      return TaskUnderstanding(
        title: title,
        priority: priority,
        dueDate: dueDate,
        subtasks: subtasks,
      );
    } catch (_) {
      return TaskUnderstanding(title: fallbackTitle);
    }
  }

  TaskPriority _parsePriority(String? raw) {
    return switch (raw?.toLowerCase()) {
      'high' => TaskPriority.high,
      'medium' => TaskPriority.medium,
      'low' => TaskPriority.low,
      _ => TaskPriority.none,
    };
  }

  DateTime? _parseDueDate(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString();
    return DateTime.tryParse(s);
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
Extract structured task data from natural language. Return ONLY a JSON object.

Current date/time: $dateStr

JSON schema (return exactly this structure, no extra fields):
{
  "title": "concise task title — keep the original language, remove timing/priority words",
  "priority": "none" | "low" | "medium" | "high",
  "dueDate": null | "YYYY-MM-DDTHH:mm:ss",
  "subtasks": [] | [{"title": "item"}]
}

Rules:
- priority: high for urgent/critical/срочно; medium for important/важно; low for whenever; none otherwise
- dueDate: compute from current date. If only a date is given (no time), use T00:00:00. Return null if no date.
- subtasks: if the input is a shopping/to-do list (e.g. "buy milk, eggs, bread"), set title to the action ("Buy") and list each item as a subtask. Otherwise leave subtasks empty.
- Return ONLY the raw JSON, no markdown fences, no extra text.
''';
  }
}
