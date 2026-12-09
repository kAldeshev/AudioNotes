import 'package:flutter/material.dart';

import '../../../../core/design/motion.dart';
import '../../../../core/design/swipe_to_delete.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/recurrence/presentation/widgets/recurrence_summary.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/subtask.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_category.dart';

/// A task card: tags on top, the title large and light, dates below.
/// An open high-priority task is filled with the highlight colour so the
/// important work stands out from the rest of the list.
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

/// Colours of one card, which change when it is highlighted or selected.
class _Ink {
  const _Ink({
    required this.background,
    required this.text,
    required this.muted,
    required this.line,
    required this.highlighted,
  });

  final Color background;
  final Color text;
  final Color muted;
  final Color line;
  final bool highlighted;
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

  _Ink _ink(ThemeData theme, AppPalette palette) {
    final scheme = theme.colorScheme;
    if (widget.selected) {
      return _Ink(
        background: scheme.primaryContainer,
        text: scheme.onPrimaryContainer,
        muted: scheme.onPrimaryContainer.withValues(alpha: 0.7),
        line: scheme.onPrimaryContainer.withValues(alpha: 0.25),
        highlighted: true,
      );
    }
    final task = widget.task;
    if (!task.isCompleted && task.priority == TaskPriority.high) {
      return _Ink(
        background: palette.highlight,
        text: palette.onHighlight,
        muted: palette.onHighlight.withValues(alpha: 0.7),
        line: palette.onHighlight.withValues(alpha: 0.25),
        highlighted: true,
      );
    }
    return _Ink(
      background: theme.cardTheme.color ?? scheme.surfaceContainerLow,
      text: scheme.onSurface,
      muted: scheme.onSurfaceVariant,
      line: scheme.outlineVariant,
      highlighted: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final palette = context.palette;
    final task = widget.task;
    final hasSubtasks = task.subtasks.isNotEmpty;
    final ink = _ink(theme, palette);
    final radius = BorderRadius.circular(Radii.card);

    return SwipeToDelete(
      enabled: !widget.selecting,
      confirm: () async =>
          await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(tr('Delete task?')),
              content: Text(
                task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(tr('Cancel')),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(tr('Delete')),
                ),
              ],
            ),
          ) ??
          false,
      onDeleted: widget.onDelete,
      child: Pressable(
        pressedScale: 0.98,
        child: Semantics(
          selected: widget.selecting ? widget.selected : null,
          child: AnimatedContainer(
            duration: AppMotion.duration,
            curve: AppMotion.curve,
            decoration: BoxDecoration(
              color: ink.background,
              borderRadius: radius,
            ),
            child: Material(
              type: MaterialType.transparency,
              borderRadius: radius,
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
                    padding: const EdgeInsets.fromLTRB(
                        Space.xs, Space.sm, Space.sm, Space.md),
                    child: AnimatedSize(
                      duration: AppMotion.duration,
                      curve: AppMotion.curve,
                      alignment: Alignment.topCenter,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _MainRow(
                            task: task,
                            info: widget.info,
                            ink: ink,
                            onToggle: widget.onToggle,
                            onEdit: widget.onEdit,
                          ),
                          if (hasSubtasks)
                            _SubtaskSummary(
                              subtasks: task.subtasks,
                              expanded: _expanded,
                              ink: ink,
                            ),
                          if (hasSubtasks && _expanded) ...[
                            const SizedBox(height: 6),
                            Padding(
                              padding: const EdgeInsets.only(left: 52),
                              child: Column(
                                children: task.subtasks
                                    .map((s) => _SubtaskItem(
                                          subtask: s,
                                          ink: ink,
                                          onToggle: () =>
                                              widget.onToggleSubtask(s),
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
          ),
        ),
      ),
    );
  }
}

class _MainRow extends StatelessWidget {
  final Task task;
  final TrackerInfo info;
  final _Ink ink;
  final VoidCallback onToggle;
  final VoidCallback onEdit;

  const _MainRow({
    required this.task,
    required this.info,
    required this.ink,
    required this.onToggle,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    // "Not started" and "Done" go without saying (the check mark shows
    // them); only a status in between, like "In progress", gets a tag.
    final plain = info.choices
        .where((c) => c.isDone == task.isCompleted)
        .firstOrNull
        ?.name;
    final effective =
        info.effectiveStatus(task.status, isCompleted: task.isCompleted);
    final status = effective == plain ? null : effective;
    final priority = task.priority == TaskPriority.none
        ? null
        : info.priorities[task.priority.name] ?? task.priority.label;
    final people = info.hasAssignee
        ? (task.assigneeIds ?? const <String>[])
            .map((id) => info.people[id])
            .whereType<String>()
            .join(', ')
        : '';
    final hasTags = priority != null ||
        status != null ||
        task.category != TaskCategory.other;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TaskCheckbox(
          isCompleted: task.isCompleted,
          onToggle: onToggle,
          ink: ink,
        ),
        const SizedBox(width: Space.xxs),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasTags) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (priority != null)
                        _Pill(
                          label: priority,
                          strong: task.priority == TaskPriority.high,
                          ink: ink,
                          dot: palette.priority(task.priority),
                        ),
                      if (task.category != TaskCategory.other)
                        _Pill(
                          label: task.category.label,
                          ink: ink,
                          dot: palette.category(task.category),
                        ),
                      if (status != null) _Pill(label: status, ink: ink),
                    ],
                  ),
                  const SizedBox(height: Space.xs),
                ],
                Text(
                  task.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 18,
                    height: 1.28,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w400,
                    color: task.isCompleted
                        ? ink.muted.withValues(alpha: 0.6)
                        : ink.text,
                    decoration:
                        task.isCompleted ? TextDecoration.lineThrough : null,
                    decorationColor: ink.muted,
                  ),
                ),
                if (task.description.isNotEmpty) ...[
                  const SizedBox(height: Space.xxs),
                  Text(
                    task.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: ink.muted,
                    ),
                  ),
                ],
                _MetaRows(task: task, people: people, ink: ink),
              ],
            ),
          ),
        ),
        _EditButton(onEdit: onEdit, ink: ink),
      ],
    );
  }
}

/// Dates, reminder, people, repeat and completion, one per line.
class _MetaRows extends StatelessWidget {
  final Task task;
  final String people;
  final _Ink ink;

  const _MetaRows(
      {required this.task, required this.people, required this.ink});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final rows = <Widget>[];
    final due = task.dueDate;
    if (due != null) {
      final day = DateTime(due.year, due.month, due.day);
      final overdue = day.isBefore(today) && !task.isCompleted;
      final isToday = day == today;
      rows.add(_Meta(
        icon: Icons.calendar_today_outlined,
        text: DateFormatter.formatDueDate(due),
        color: overdue
            ? (ink.highlighted ? ink.text : palette.red)
            : isToday && !ink.highlighted
                ? palette.yellow
                : ink.muted,
        bold: overdue || isToday,
      ));
    }
    final reminder = task.reminderAt;
    if (reminder != null) {
      final past = reminder.isBefore(now);
      rows.add(_Meta(
        icon: past
            ? Icons.notifications_off_outlined
            : Icons.notifications_none_rounded,
        text: DateFormatter.formatDueDate(reminder),
        color: past ? ink.muted.withValues(alpha: 0.7) : ink.muted,
      ));
    }
    if (people.isNotEmpty) {
      rows.add(_Meta(
        icon: Icons.person_outline_rounded,
        text: people,
        color: ink.muted,
      ));
    }
    if (task.isRecurring || task.isOccurrence) {
      rows.add(RecurrenceSummary(rrule: task.rrule ?? ''));
    }
    if (task.isCompleted && task.completedAt != null) {
      rows.add(_Meta(
        icon: Icons.check_circle_outline_rounded,
        text: tr('Completed {0}',
            {'0': DateFormatter.formatDueDate(task.completedAt!)}),
        color: ink.muted,
      ));
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: Space.xxs),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final bool bold;

  const _Meta({
    required this.icon,
    required this.text,
    required this.color,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.3,
              color: color,
              fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}

/// A rounded tag. The strong one is inverted, for high priority; the rest
/// are quiet, with a coloured dot carrying the meaning.
class _Pill extends StatelessWidget {
  final String label;
  final _Ink ink;
  final bool strong;
  final Color? dot;

  const _Pill({
    required this.label,
    required this.ink,
    this.strong = false,
    this.dot,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final Color bg;
    final Color fg;
    if (strong) {
      bg = ink.highlighted ? ink.text : palette.pillStrong;
      fg = ink.highlighted ? ink.background : palette.onPillStrong;
    } else {
      bg = ink.highlighted ? ink.text.withValues(alpha: 0.1) : palette.pillSoft;
      fg = ink.highlighted ? ink.text : palette.onPillSoft;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null && !strong) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _EditButton extends StatelessWidget {
  final VoidCallback onEdit;
  final _Ink ink;

  const _EditButton({required this.onEdit, required this.ink});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tr('Edit'),
      onPressed: onEdit,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(36),
        minimumSize: const Size.square(36),
        side: BorderSide(color: ink.line),
        foregroundColor: ink.muted,
      ),
      icon: const Icon(Icons.edit_outlined, size: 17),
    );
  }
}

class _SubtaskSummary extends StatelessWidget {
  final List<Subtask> subtasks;
  final bool expanded;
  final _Ink ink;

  const _SubtaskSummary({
    required this.subtasks,
    required this.expanded,
    required this.ink,
  });

  @override
  Widget build(BuildContext context) {
    final done = subtasks.where((s) => s.isCompleted).length;
    return Semantics(
      button: true,
      expanded: expanded,
      child: Padding(
        padding: const EdgeInsets.only(left: 52, top: Space.xs),
        child: Row(
          children: [
            Icon(Icons.checklist_rounded, size: 15, color: ink.muted),
            const SizedBox(width: 6),
            Text(
              tr('Subtasks {0}/{1}', {'0': done, '1': subtasks.length}),
              style: TextStyle(fontSize: 13, color: ink.muted),
            ),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: AppMotion.duration,
              curve: AppMotion.curve,
              child:
                  Icon(Icons.expand_more_rounded, size: 18, color: ink.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubtaskItem extends StatelessWidget {
  final Subtask subtask;
  final _Ink ink;
  final VoidCallback onToggle;

  const _SubtaskItem({
    required this.subtask,
    required this.ink,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(Radii.chip),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            _Circle(done: subtask.isCompleted, size: 18, ink: ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                subtask.title,
                style: TextStyle(
                  fontSize: 15,
                  color: subtask.isCompleted
                      ? ink.muted.withValues(alpha: 0.6)
                      : ink.text,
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

/// The round check mark: hollow when open, filled when done.
class _Circle extends StatelessWidget {
  final bool done;
  final double size;
  final _Ink ink;

  const _Circle({required this.done, required this.size, required this.ink});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = ink.highlighted ? ink.text : scheme.primary;
    final check = ink.highlighted ? ink.background : scheme.onPrimary;
    return AnimatedContainer(
      duration: AppMotion.duration,
      curve: AppMotion.curve,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? fill : Colors.transparent,
        border: Border.all(
          color: done ? fill : ink.muted.withValues(alpha: 0.8),
          width: 1.6,
        ),
      ),
      child: done
          ? Icon(Icons.check_rounded, size: size * 0.62, color: check)
          : null,
    );
  }
}

class _TaskCheckbox extends StatelessWidget {
  final bool isCompleted;
  final VoidCallback onToggle;
  final _Ink ink;

  const _TaskCheckbox({
    required this.isCompleted,
    required this.onToggle,
    required this.ink,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isCompleted ? tr('Mark task active') : tr('Mark task completed'),
      child: InkResponse(
        onTap: onToggle,
        radius: 24,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: _Circle(done: isCompleted, size: 24, ink: ink),
          ),
        ),
      ),
    );
  }
}
