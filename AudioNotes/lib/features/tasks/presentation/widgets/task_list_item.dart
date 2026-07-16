import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/subtask.dart';
import '../../domain/entities/task.dart';

class TaskListItem extends StatelessWidget {
  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onEdit;
  final void Function(Subtask) onToggleSubtask;

  const TaskListItem({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onDelete,
    required this.onEdit,
    required this.onToggleSubtask,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      background: _DeleteBackground(theme: theme),
      confirmDismiss: (_) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete task?'),
          content: Text(
            task.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
      onDismissed: (_) => onDelete(),
      child: Card(
        child: InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MainRow(
                  task: task,
                  onToggle: onToggle,
                  onEdit: onEdit,
                  theme: theme,
                ),
                if (task.subtasks.isNotEmpty) ...[
                  const Divider(height: 12, thickness: 0.5),
                  Padding(
                    padding: const EdgeInsets.only(left: 36),
                    child: Column(
                      children: task.subtasks
                          .map((s) => _SubtaskItem(
                                subtask: s,
                                onToggle: () => onToggleSubtask(s),
                              ))
                          .toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: -0.05);
  }
}

class _MainRow extends StatelessWidget {
  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final ThemeData theme;

  const _MainRow({
    required this.task,
    required this.onToggle,
    required this.onEdit,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: _TaskCheckbox(isCompleted: task.isCompleted, onToggle: onToggle),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (task.priority != TaskPriority.none) ...[
                    _PriorityDot(priority: task.priority),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      task.title,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: task.isCompleted
                            ? theme.colorScheme.onSurface.withValues(alpha: 0.4)
                            : theme.colorScheme.onSurface,
                        decoration:
                            task.isCompleted ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                ],
              ),
              if (task.dueDate != null) ...[
                const SizedBox(height: 3),
                _DueDateRow(dueDate: task.dueDate!, theme: theme),
              ],
              const SizedBox(height: 3),
              Text(
                DateFormatter.format(task.createdAt),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
        ),
        if (task.isCompleted)
          Padding(
            padding: const EdgeInsets.only(right: 4, top: 2),
            child: Icon(
              Icons.check_circle_outline_rounded,
              size: 18,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.edit_outlined, size: 18),
          onPressed: onEdit,
          visualDensity: VisualDensity.compact,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
        ),
      ],
    );
  }
}

class _DueDateRow extends StatelessWidget {
  final DateTime dueDate;
  final ThemeData theme;

  const _DueDateRow({required this.dueDate, required this.theme});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final isOverdue = dueDay.isBefore(today);
    final isToday = dueDay == today;

    final Color color;
    if (isOverdue) {
      color = theme.colorScheme.error;
    } else if (isToday) {
      color = Colors.amber.shade700;
    } else {
      color = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    }

    return Row(
      children: [
        Icon(Icons.schedule_rounded, size: 11, color: color),
        const SizedBox(width: 3),
        Text(
          DateFormatter.formatDueDate(dueDate),
          style: GoogleFonts.inter(
            fontSize: 11,
            color: color,
            fontWeight: isOverdue || isToday ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

class _PriorityDot extends StatelessWidget {
  final TaskPriority priority;

  const _PriorityDot({required this.priority});

  @override
  Widget build(BuildContext context) {
    final color = switch (priority) {
      TaskPriority.high => Colors.red.shade400,
      TaskPriority.medium => Colors.amber.shade500,
      TaskPriority.low => Colors.green.shade400,
      TaskPriority.none => Colors.transparent,
    };

    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

class _SubtaskItem extends StatelessWidget {
  final Subtask subtask;
  final VoidCallback onToggle;

  const _SubtaskItem({required this.subtask, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            _SmallCheckbox(isCompleted: subtask.isCompleted, theme: theme),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                subtask.title,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: subtask.isCompleted
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.38)
                      : theme.colorScheme.onSurface.withValues(alpha: 0.8),
                  decoration:
                      subtask.isCompleted ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallCheckbox extends StatelessWidget {
  final bool isCompleted;
  final ThemeData theme;

  const _SmallCheckbox({required this.isCompleted, required this.theme});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 17,
      height: 17,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isCompleted
            ? theme.colorScheme.primary.withValues(alpha: 0.65)
            : Colors.transparent,
        border: Border.all(
          color: isCompleted
              ? theme.colorScheme.primary
              : theme.colorScheme.outline.withValues(alpha: 0.55),
          width: 1.5,
        ),
      ),
      child: isCompleted
          ? Icon(Icons.check_rounded, size: 9, color: theme.colorScheme.onPrimary)
          : null,
    );
  }
}

class _TaskCheckbox extends StatelessWidget {
  final bool isCompleted;
  final VoidCallback onToggle;

  const _TaskCheckbox({required this.isCompleted, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onToggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isCompleted ? theme.colorScheme.primary : Colors.transparent,
          border: Border.all(
            color: isCompleted
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
            width: 2,
          ),
        ),
        child: isCompleted
            ? Icon(
                Icons.check_rounded,
                size: 14,
                color: theme.colorScheme.onPrimary,
              )
            : null,
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  final ThemeData theme;

  const _DeleteBackground({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(
        Icons.delete_outline_rounded,
        color: theme.colorScheme.error,
      ),
    );
  }
}
