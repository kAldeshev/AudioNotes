import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/recurrence/presentation/widgets/recurrence_summary.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/subtask.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_category.dart';

class TaskListItem extends StatefulWidget {
  final Task task;
  final TrackerInfo info;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onEdit;
  final void Function(Subtask) onToggleSubtask;

  /// While selecting, a tap anywhere on the card calls [onSelect].
  final bool selecting;
  final bool selected;
  final VoidCallback? onSelect;

  const TaskListItem({
    super.key,
    required this.task,
    this.info = TrackerInfo.local,
    required this.onToggle,
    required this.onDelete,
    required this.onEdit,
    required this.onToggleSubtask,
    this.selecting = false,
    this.selected = false,
    this.onSelect,
  });

  @override
  State<TaskListItem> createState() => _TaskListItemState();
}

class _TaskListItemState extends State<TaskListItem>
    with AutomaticKeepAliveClientMixin {
  bool _expanded = false;

  // Stay open while scrolled out of view.
  @override
  bool get wantKeepAlive => _expanded;

  void _toggleExpanded() {
    setState(() => _expanded = !_expanded);
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final task = widget.task;
    final hasSubtasks = task.subtasks.isNotEmpty;

    return Dismissible(
      key: ValueKey(task.id),
      direction: widget.selecting
          ? DismissDirection.none
          : DismissDirection.endToStart,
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
      onDismissed: (_) => widget.onDelete(),
      child: Semantics(
        selected: widget.selecting ? widget.selected : null,
        child: Card(
          color: widget.selected ? theme.colorScheme.secondaryContainer : null,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.selecting
                ? widget.onSelect
                : hasSubtasks
                    ? _toggleExpanded
                    : null,
            onLongPress: widget.onSelect,
            child: IgnorePointer(
              ignoring: widget.selecting,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _MainRow(
                      task: task,
                      info: widget.info,
                      onToggle: widget.onToggle,
                      onEdit: widget.onEdit,
                      theme: theme,
                    ),
                    if (hasSubtasks)
                      _SubtaskSummary(
                        subtasks: task.subtasks,
                        expanded: _expanded,
                        theme: theme,
                      ),
                    if (hasSubtasks && _expanded) ...[
                      const Divider(height: 12, thickness: 0.5),
                      Padding(
                        padding: const EdgeInsets.only(left: 36),
                        child: Column(
                          children: task.subtasks
                              .map((s) => _SubtaskItem(
                                    subtask: s,
                                    onToggle: () => widget.onToggleSubtask(s),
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
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: -0.05);
  }
}

class _SubtaskSummary extends StatelessWidget {
  final List<Subtask> subtasks;
  final bool expanded;
  final ThemeData theme;

  const _SubtaskSummary({
    required this.subtasks,
    required this.expanded,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final color = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final done = subtasks.where((s) => s.isCompleted).length;
    return Semantics(
      button: true,
      expanded: expanded,
      child: Padding(
        padding: const EdgeInsets.only(left: 60, top: 6),
        child: Row(
          children: [
            Icon(Icons.checklist_rounded, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              'Subtasks $done/${subtasks.length}',
              style: GoogleFonts.inter(fontSize: 12, color: color),
            ),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 150),
              child: Icon(Icons.expand_more_rounded, size: 18, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _MainRow extends StatelessWidget {
  final Task task;
  final TrackerInfo info;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final ThemeData theme;

  const _MainRow({
    required this.task,
    required this.info,
    required this.onToggle,
    required this.onEdit,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final status =
        info.effectiveStatus(task.status, isCompleted: task.isCompleted);
    final priority = task.priority == TaskPriority.none
        ? null
        : info.priorities[task.priority.name] ?? task.priority.label;
    final people = info.hasAssignee
        ? (task.assigneeIds ?? const <String>[])
            .map((id) => info.people[id])
            .whereType<String>()
            .join(', ')
        : '';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child:
              _TaskCheckbox(isCompleted: task.isCompleted, onToggle: onToggle),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: task.isCompleted
                            ? theme.colorScheme.onSurface.withValues(alpha: 0.4)
                            : theme.colorScheme.onSurface,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  task.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (status != null)
                    _Chip(label: status, color: theme.colorScheme.primary),
                  if (priority != null)
                    _Chip(
                        label: priority, color: _priorityColor(task.priority)),
                  if (task.category != TaskCategory.other)
                    _CategoryChip(category: task.category),
                ],
              ),
              if (people.isNotEmpty) ...[
                const SizedBox(height: 3),
                _AssigneeRow(names: people, theme: theme),
              ],
              if (task.isRecurring || task.isOccurrence) ...[
                const SizedBox(height: 3),
                RecurrenceSummary(rrule: task.rrule ?? ''),
              ],
              if (task.reminderAt != null) ...[
                const SizedBox(height: 3),
                _ReminderRow(reminderAt: task.reminderAt!, theme: theme),
              ],
              if (task.dueDate != null) ...[
                const SizedBox(height: 3),
                _DueDateRow(dueDate: task.dueDate!, theme: theme),
              ],
              if (task.isCompleted && task.completedAt != null) ...[
                const SizedBox(height: 3),
                _CompletedAtRow(completedAt: task.completedAt!, theme: theme),
              ],
            ],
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

class _CategoryChip extends StatelessWidget {
  final TaskCategory category;

  const _CategoryChip({required this.category});

  @override
  Widget build(BuildContext context) {
    return _Chip(label: category.label, color: _categoryColor(category));
  }

  Color _categoryColor(TaskCategory cat) => switch (cat) {
        TaskCategory.shopping => Colors.green.shade600,
        TaskCategory.work => Colors.blue.shade600,
        TaskCategory.personal => Colors.purple.shade500,
        TaskCategory.health => Colors.red.shade500,
        TaskCategory.finance => Colors.orange.shade700,
        TaskCategory.home => Colors.teal.shade600,
        TaskCategory.family => Colors.pink.shade500,
        TaskCategory.travel => Colors.indigo.shade500,
        TaskCategory.education => Colors.cyan.shade700,
        TaskCategory.other => Colors.grey.shade500,
      };
}

class _ReminderRow extends StatelessWidget {
  final DateTime reminderAt;
  final ThemeData theme;

  const _ReminderRow({required this.reminderAt, required this.theme});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isPast = reminderAt.isBefore(now);
    final color = isPast
        ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
        : theme.colorScheme.primary.withValues(alpha: 0.8);

    return Row(
      children: [
        Icon(
            isPast
                ? Icons.notifications_off_outlined
                : Icons.notifications_outlined,
            size: 11,
            color: color),
        const SizedBox(width: 3),
        Text(
          DateFormatter.formatDueDate(reminderAt),
          style: GoogleFonts.inter(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w500,
          ),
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
            fontWeight:
                isOverdue || isToday ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

class _CompletedAtRow extends StatelessWidget {
  final DateTime completedAt;
  final ThemeData theme;

  const _CompletedAtRow({required this.completedAt, required this.theme});

  @override
  Widget build(BuildContext context) {
    final color = theme.colorScheme.primary.withValues(alpha: 0.76);
    return Row(
      children: [
        Icon(Icons.check_circle_outline_rounded, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          'Completed ${DateFormatter.formatDueDate(completedAt)}',
          style: GoogleFonts.inter(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

Color _priorityColor(TaskPriority priority) => switch (priority) {
      TaskPriority.high => Colors.red.shade400,
      TaskPriority.medium => Colors.amber.shade700,
      TaskPriority.low => Colors.green.shade600,
      TaskPriority.none => Colors.transparent,
    };

class _Chip extends StatelessWidget {
  final String label;
  final Color color;

  const _Chip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _AssigneeRow extends StatelessWidget {
  final String names;
  final ThemeData theme;

  const _AssigneeRow({required this.names, required this.theme});

  @override
  Widget build(BuildContext context) {
    final color = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    return Row(
      children: [
        Icon(Icons.person_outline_rounded, size: 11, color: color),
        const SizedBox(width: 3),
        Expanded(
          child: Text(
            names,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 11, color: color),
          ),
        ),
      ],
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
          ? Icon(Icons.check_rounded,
              size: 9, color: theme.colorScheme.onPrimary)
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
    return Semantics(
      button: true,
      label: isCompleted ? 'Mark task active' : 'Mark task completed',
      child: InkResponse(
        onTap: onToggle,
        radius: 24,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 23,
              height: 23,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCompleted
                    ? theme.colorScheme.primary
                    : Colors.transparent,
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
          ),
        ),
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
