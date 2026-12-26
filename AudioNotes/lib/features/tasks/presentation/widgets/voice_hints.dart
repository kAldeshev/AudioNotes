import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../notion_sync/presentation/providers/notion_providers.dart';
import '../providers/providers.dart';

/// Words to say so that the AI fills in the fields of a voice task. Names of
/// priorities, statuses and projects are the user's own.
class VoiceHints extends ConsumerStatefulWidget {
  const VoiceHints({super.key, this.title});

  /// Defaults to "What to say".
  final String? title;

  @override
  ConsumerState<VoiceHints> createState() => _VoiceHintsState();
}

class _VoiceHintsState extends ConsumerState<VoiceHints> {
  static const _openKey = 'voice_hints_open';
  late bool _open =
      ref.read(sharedPreferencesProvider).getBool(_openKey) ?? true;

  void _toggle() {
    setState(() => _open = !_open);
    ref.read(sharedPreferencesProvider).setBool(_openKey, _open);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefs = ref.watch(sharedPreferencesProvider);
    final projectId =
        ref.watch(tasksProvider.select((s) => s.currentProjectId));
    final info = ref.watch(trackerInfoProvider(projectId));
    final projects = ref.watch(projectsProvider).projects;
    final hasAiKey = AppConstants.openAiApiKey.isNotEmpty ||
        AppConstants.anthropicApiKey.isNotEmpty ||
        ref.watch(aiKeyStoreProvider)[
                prefs.getString(AppConstants.aiProviderTypeKey) ?? 'openai'] !=
            null;

    String quoted(Iterable<String> phrases) =>
        phrases.map((p) => '«$p»').join(', ');
    final priorityNames = [
      for (final level in ['high', 'medium', 'low'])
        if (info.priorities[level] case final name?) name,
    ];
    final project = projects
            .where((p) => p.id != projectId)
            .map((p) => p.name)
            .firstOrNull ??
        'Работа';

    final hints = <(IconData, String, String)>[
      (
        Icons.event_outlined,
        tr('Due date'),
        quoted(['до пятницы', 'срок 15 декабря'])
      ),
      (Icons.alarm_rounded, tr('Reminder'), quoted(['напомни завтра в 9:00'])),
      (
        Icons.flag_outlined,
        tr('Priority'),
        priorityNames.isEmpty
            ? quoted(['срочно', 'важно', 'не срочно'])
            : quoted(priorityNames.map((n) => 'приоритет $n')),
      ),
      (
        Icons.radio_button_checked_rounded,
        tr('Status'),
        quoted(info.choices.take(3).map((s) => 'статус ${s.name}')),
      ),
      (Icons.folder_outlined, tr('Project'), quoted(['в проект $project'])),
      (
        Icons.category_outlined,
        tr('Category'),
        quoted(['категория покупки', 'категория здоровье']),
      ),
      (
        Icons.repeat_rounded,
        tr('Repeat'),
        quoted(['каждый понедельник в 9', 'каждые 2 недели']),
      ),
      (
        Icons.checklist_rounded,
        tr('Subtasks'),
        quoted(['подзадачи: молоко, хлеб, яйца']),
      ),
    ];

    final muted = theme.colorScheme.onSurfaceVariant;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _toggle,
            child: Semantics(
              button: true,
              expanded: _open,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline_rounded,
                        size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.title ?? tr('What to say'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 150),
                      child: Icon(Icons.expand_more_rounded, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_open)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (icon, field, phrases) in hints)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, size: 16, color: muted),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 104, // fits "Напоминание"
                              child: Text(
                                field,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                phrases,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'For example: «Срочно сдать отчёт до пятницы, напомни '
                      'в четверг в 10, в проект $project, подзадачи: собрать '
                      'данные, сделать графики»',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    if (!hasAiKey) ...[
                      const SizedBox(height: 8),
                      Text(
                        tr('These words work once an AI key is added in '
                            'Settings → AI Insights. Without it, the task keeps '
                            'only the text.'),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
