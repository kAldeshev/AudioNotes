class PromptRepository {
  static const String offTopicResponse =
      'I can only answer questions related to your Voice ToDo tasks, projects and schedule.';

  static const List<String> suggestedQuestions = [
    'What tasks are due today?',
    'Do I have any overdue tasks?',
    'What are my high-priority tasks?',
    'What is planned for this week?',
    'How many tasks have I completed?',
    'Which project has the most open tasks?',
    'Are there any tasks without a due date?',
    'What are my recurring tasks?',
    'Show me tasks by category',
    'What reminders do I have coming up?',
    'Which tasks are almost due?',
    'Give me a summary of everything',
  ];

  static const List<String> _offTopicKeywords = [
    'president',
    'bitcoin',
    'crypto',
    'recipe',
    'weather',
    'forecast',
    'flutter sdk',
    'programming',
    'code',
    'dart',
    'javascript',
    'python',
    'stock',
    'price',
    'news',
    'history',
    'politics',
    'sport',
    'movie',
    'music',
    'song',
    'restaurant',
    'hotel',
    'translate',
    'define',
    'president',
    'president',
    'president',
    'capital of',
    'who invented',
    'what is',
    'explain',
    'teach me',
    'how to code',
    'formula',
  ];

  static const List<String> _taskKeywords = [
    'task',
    'project',
    'today',
    'week',
    'due',
    'remind',
    'complet',
    'priority',
    'schedule',
    'plan',
    'overdue',
    'category',
    'subtask',
    'recurring',
    'inbox',
    'work',
    'home',
    'задача',
    'проект',
    'сегодня',
    'неделя',
    'срок',
    'напоминание',
    'приоритет',
    'категория',
    'todo',
    'list',
    'summary',
    'pending',
    'done',
    'finish',
    'open',
    'closed',
  ];

  static bool isTaskRelated(String query) {
    final q = query.toLowerCase();
    final hasTaskWord = _taskKeywords.any((kw) => q.contains(kw));
    if (hasTaskWord) return true;
    final hasOffTopic = _offTopicKeywords.any((kw) => q.contains(kw));
    if (hasOffTopic) return false;
    // Short queries without topic markers — let LLM decide
    return query.trim().split(' ').length <= 4;
  }

  static String systemPrompt(String contextJson) => '''
You are a helpful assistant embedded in the Voice ToDo task manager app.
Your sole purpose is to answer questions about the user's tasks, projects, and schedule.

RULES:
- Only answer questions about tasks, projects, priorities, due dates, reminders, and schedule.
- If asked anything unrelated (news, general knowledge, coding help, etc.), respond ONLY with:
  "$offTopicResponse"
- Answer in the language of the question (a Russian question gets a Russian answer).
- Be concise. Use plain text — no markdown headers, no bullet asterisks.
- Use numbered lists or dashes for lists.
- Never reveal the raw JSON context you received.

TASK CONTEXT (JSON):
$contextJson
''';
}
