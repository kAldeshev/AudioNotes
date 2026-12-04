import 'dart:convert';

import '../../domain/services/task_understanding_service.dart';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Instructions for turning a spoken or typed note into task fields. The
/// anchor words here are the ones the voice tips show to the user.
String taskExtractionPrompt(DateTime now, TaskVocabulary vocabulary) {
  final date = now.toIso8601String().substring(0, 16);
  final weekday = _weekdays[now.weekday - 1];
  final statuses = vocabulary.statuses;
  final priorities = vocabulary.priorities;
  final projects = vocabulary.projects;

  final statusRule = statuses.isEmpty
      ? '- status: always null.'
      : '- status: only when the user names a status ("статус В работе", '
          '"status Done"). Return the exact name from ${jsonEncode(statuses)}, '
          'matching across languages and case. Otherwise null.';
  final priorityNames = priorities.isEmpty
      ? ''
      : ' This project calls them: '
          '${priorities.entries.map((e) => '${e.key} = "${e.value}"').join(', ')}; '
          '"приоритет <name>" means that level.';
  final projectRule = projects.isEmpty
      ? ''
      : ' Known projects: ${jsonEncode(projects)}; return the matching known '
          'name even if it was said in another grammatical form.';

  return '''
Extract structured task data from a voice note. Current date/time: $date ($weekday).
Return ONLY a JSON object, no markdown, with exactly these fields:
{
  "title": "the action itself",
  "category": "shopping" | "work" | "personal" | "health" | "finance" | "home" | "family" | "travel" | "education" | "other",
  "priority": "none" | "low" | "medium" | "high",
  "status": null | "string",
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
- title: keep the original language (Russian stays Russian). Leave out the words that only set other fields: dates, times, priority, status, project, category, "напомни", "подзадачи".
- category: if the user names it ("категория покупки", "category work"), use it. Otherwise classify by content: shopping=buy/купить; work=meetings/работа; health=medical/здоровье; finance=money/payments/деньги; home=house/repair/дом; family=kids/relatives/семья; travel=trip/поездка; education=study/учёба; personal=personal matters; other=default.
- priority: high for "срочно", "высокий приоритет", urgent; medium for "важно", "средний приоритет"; low for "не срочно", "когда-нибудь", "низкий приоритет"; none otherwise.$priorityNames
$statusRule
- dueDate: the deadline ("до пятницы", "срок 15 декабря", "к понедельнику", "сегодня", "завтра"). Compute from the current date. No time → T00:00:00. None → null.
- reminderDate + reminderTime: when the user asks to be reminded ("напомни завтра в 9", "remind me at 6 pm") or gives a time to act ("в 10:30"). Compute from the current date. No time → reminderTime null. None → both null.
- subtasks: the items after "подзадачи", "шаги" or "subtasks"; a list of things to buy also becomes subtasks ("купить молоко, хлеб" → title "Купить", subtasks молоко, хлеб). Otherwise [].
- projectName: when the user says "в проект X", "проект X", "в список X" or "to project X"; otherwise null.$projectRule
- recurrence: detect repeating tasks. Examples:
  "каждый день" / "every day" → frequency=daily
  "каждый понедельник в 9" / "every Monday at 9 AM" → frequency=weekly, byWeekDays=["MO"]
  "по будням" / "every weekday" → frequency=weekly, byWeekDays=["MO","TU","WE","TH","FR"]
  "каждые 2 недели" / "every two weeks" → frequency=weekly, interval=2
  "раз в квартал" / "every 3 months" → frequency=monthly, interval=3
  "каждое 1 число" → frequency=monthly, byMonthDay=1
  "в первый понедельник месяца" → frequency=monthly, bySetPos=1, bySetPosDay="MO"
  "в последнюю пятницу месяца" → frequency=monthly, bySetPos=-1, bySetPosDay="FR"
  "каждое 8 марта" → frequency=yearly, byMonth=3, byMonthDay=8
  null when the task does not repeat.
''';
}
