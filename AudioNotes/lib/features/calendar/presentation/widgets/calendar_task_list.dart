import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/motion.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../features/tasks/domain/entities/task.dart';
import '../../../../features/tasks/presentation/providers/providers.dart';
import '../../../../features/tasks/presentation/widgets/edit_task_sheet.dart';

class CalendarTaskList extends ConsumerWidget {
  final List<Task> tasks;
  final DateTime? day;

  const CalendarTaskList({
    super.key,
    required this.tasks,
    required this.day,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    if (tasks.isEmpty) {
      final label = day != null
          ? tr('No reminders on {0}', {'0': DateFormat.MMMd().format(day!)})
          : tr('No reminders on this day');
      return Center(
        child: Text(
          label,
          style: TextStyle(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: tasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final task = tasks[index];
        return _CalendarTaskCard(task: task);
      },
    );
  }
}

class _CalendarTaskCard extends ConsumerWidget {
  final Task task;

  const _CalendarTaskCard({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final timeLabel = task.reminderAt != null
        ? DateFormat('HH:mm').format(task.reminderAt!)
        : '';

    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openEdit(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Checkbox(
                value: task.isCompleted,
                onChanged: (_) =>
                    ref.read(tasksProvider.notifier).toggleTask(task),
                shape: const CircleBorder(),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.isCompleted
                            ? theme.colorScheme.onSurface
                                .withValues(alpha: 0.45)
                            : null,
                      ),
                    ),
                    if (timeLabel.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        timeLabel,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEdit(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: AppMotion.sheet,
      builder: (_) => EditTaskSheet(task: task),
    );
  }
}
