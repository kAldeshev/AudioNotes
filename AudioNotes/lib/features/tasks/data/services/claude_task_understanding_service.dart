import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/constants/app_constants.dart';
import '../../../../core/recurrence/domain/entities/recurrence_frequency.dart';
import '../../../../core/recurrence/domain/entities/recurrence_rule.dart';
import '../../../../core/recurrence/domain/entities/rrule_weekday.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/task_category.dart';
import '../../domain/services/task_understanding_service.dart';

class ClaudeTaskUnderstandingService implements TaskUnderstandingService {
  const ClaudeTaskUnderstandingService(
      {this.apiKey = AppConstants.anthropicApiKey});

  final String apiKey;

  @override
  Future<TaskUnderstanding> understand(String text, DateTime now) async {
    final response = await http.post(
      Uri.parse('https://api.anthropic.com/v1/messages'),
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'model': 'claude-haiku-4-5-20251001',
        'max_tokens': 500,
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
    final rawText =
        (contentList.first as Map<String, dynamic>)['text'] as String;
    return _parse(rawText.trim(), text);
  }

  TaskUnderstanding _parse(String rawText, String fallbackTitle) {
    try {
      final match = RegExp(r'\{[\s\S]*\}').firstMatch(rawText);
      if (match == null) throw const FormatException('no JSON object');

      final map = jsonDecode(match.group(0)!) as Map<String, dynamic>;

      final title = (map['title'] as String?)?.trim();
      if (title == null || title.isEmpty) {
        throw const FormatException('empty title');
      }

      final reminderAt =
          _parseReminder(map['reminderDate'], map['reminderTime']);
      final dueDate = _parseDueDate(map['dueDate']) ?? reminderAt;

      final projectName = (map['projectName'] as String?)?.trim();

      return TaskUnderstanding(
        title: title,
        category: TaskCategory.fromString(map['category'] as String?),
        priority: _parsePriority(map['priority'] as String?),
        dueDate: dueDate,
        reminderAt: reminderAt,
        subtasks: _parseSubtasks(map['subtasks']),
        projectName: (projectName?.isEmpty ?? true) ? null : projectName,
        recurrenceRule: _parseRecurrence(map['recurrence']),
      );
    } catch (_) {
      return TaskUnderstanding(title: fallbackTitle);
    }
  }

  RecurrenceRule? _parseRecurrence(dynamic raw) {
    if (raw == null || raw is! Map<String, dynamic>) return null;
    try {
      final freqStr = (raw['frequency'] as String?)?.toUpperCase();
      if (freqStr == null) return null;
      RecurrenceFrequency? freq;
      for (final f in RecurrenceFrequency.values) {
        if (f.rruleValue == freqStr) {
          freq = f;
          break;
        }
      }
      if (freq == null) return null;

      final interval = (raw['interval'] as int?) ?? 1;

      final byWeekDays = <RRuleWeekday>[];
      final rawDays = raw['byWeekDays'];
      if (rawDays is List) {
        for (final d in rawDays) {
          final day = RRuleWeekday.fromCode(d.toString().toUpperCase());
          if (day != null) byWeekDays.add(day);
        }
      }

      final byMonthDay = raw['byMonthDay'] as int?;
      final byMonth = raw['byMonth'] as int?;
      final bySetPos = raw['bySetPos'] as int?;

      RRuleWeekday? bySetPosDay;
      final rawSetPosDay = raw['bySetPosDay'] as String?;
      if (rawSetPosDay != null) {
        bySetPosDay = RRuleWeekday.fromCode(rawSetPosDay.toUpperCase());
      }

      return RecurrenceRule(
        frequency: freq,
        interval: interval < 1 ? 1 : interval,
        byWeekDays: bySetPos != null && bySetPosDay != null
            ? [bySetPosDay]
            : byWeekDays,
        byMonthDay: byMonthDay,
        bySetPos: bySetPos,
        byMonth: byMonth,
      );
    } catch (_) {
      return null;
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

  DateTime? _parseReminder(dynamic date, dynamic time) {
    if (date == null) return null;
    try {
      final dateStr = date.toString();
      final timeStr = time?.toString();
      if (timeStr != null && timeStr.isNotEmpty) {
        return DateTime.tryParse('${dateStr}T$timeStr:00');
      }
      return DateTime.tryParse('${dateStr}T00:00:00');
    } catch (_) {
      return null;
    }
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

JSON schema (return exactly this structure):
{
  "title": "concise task title — keep original language, remove timing/priority words",
  "category": "shopping" | "work" | "personal" | "health" | "finance" | "home" | "family" | "travel" | "education" | "other",
  "priority": "none" | "low" | "medium" | "high",
  "dueDate": null | "YYYY-MM-DDTHH:mm:ss",
  "reminderDate": null | "YYYY-MM-DD",
  "reminderTime": null | "HH:mm",
  "subtasks": [] | [{"title": "item"}],
  "projectName": null | "string",
  "recurrence": null | {
    "frequency": "daily" | "weekly" | "monthly" | "yearly",
    "interval": 1,
    "byWeekDays": null | ["MO","TU","WE","TH","FR","SA","SU"] subset,
    "byMonthDay": null | 1-31,
    "bySetPos": null | -1 | 1-5,
    "bySetPosDay": null | "MO"|"TU"|"WE"|"TH"|"FR"|"SA"|"SU",
    "byMonth": null | 1-12
  }
}

Rules:
- title: keep original language (Cyrillic/Russian unchanged)
- category: classify by content. shopping=buy/купить; work=tasks/работа; health=medical/здоровье; finance=money/деньги; home=house/дом; family=семья; travel=trip/поездка; education=study/учёба; personal=personal matters; other=default
- priority: high for urgent/critical/срочно; medium for important/важно; low otherwise; none if unspecified
- dueDate: compute from current date. No time → T00:00:00. No date → null.
- reminderDate + reminderTime: extract when/if input mentions a specific time to act. Compute from current date. No time → reminderTime null. No date → both null.
- subtasks: if input is a list (buy milk, eggs) set title to the action and list each as subtask.
- projectName: if user explicitly names a project, extract; otherwise null.
- recurrence: detect recurring patterns. Examples:
  "every Monday at 9 AM" → frequency=weekly, byWeekDays=["MO"]
  "every weekday" → frequency=weekly, byWeekDays=["MO","TU","WE","TH","FR"]
  "every two weeks" → frequency=weekly, interval=2
  "every day" → frequency=daily
  "quarterly"/"every 3 months" → frequency=monthly, interval=3
  "first Monday of each month" → frequency=monthly, bySetPos=1, bySetPosDay="MO"
  "last Friday" → frequency=monthly, bySetPos=-1, bySetPosDay="FR"
  "every March 8" → frequency=yearly, byMonth=3, byMonthDay=8
  Return null when no recurrence pattern detected.
- Return ONLY the raw JSON, no markdown fences, no extra text.
''';
  }
}
