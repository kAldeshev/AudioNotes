import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../domain/entities/priority.dart';
import '../state/tasks_state.dart';

/// Drop-down filters by priority, status and due date. Priority and status
/// names come from the project's Notion database when it is connected.
class TaskFilterBar extends StatelessWidget {
  final TasksState state;
  final TrackerInfo info;
  final ValueChanged<TaskPriority?> onPriorityChanged;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<DueFilter?> onDueChanged;

  const TaskFilterBar({
    super.key,
    required this.state,
    required this.info,
    required this.onPriorityChanged,
    required this.onStatusChanged,
    required this.onDueChanged,
  });

  @override
  Widget build(BuildContext context) {
    const priorities = [
      TaskPriority.high,
      TaskPriority.medium,
      TaskPriority.low,
      TaskPriority.none,
    ];
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          _FilterMenu<TaskPriority>(
            label: 'Priority',
            value: state.priorityFilter,
            options: {
              for (final p in priorities)
                p: p == TaskPriority.none
                    ? 'No priority'
                    : info.priorities[p.name] ?? p.label,
            },
            onChanged: onPriorityChanged,
          ),
          const SizedBox(width: 8),
          _FilterMenu<String>(
            label: 'Status',
            value: state.statusFilterFor(info),
            options: {for (final s in info.choices) s.name: s.name},
            onChanged: onStatusChanged,
          ),
          const SizedBox(width: 8),
          _FilterMenu<DueFilter>(
            label: 'Due',
            value: state.dueFilter,
            options: {for (final d in DueFilter.values) d: d.label},
            onChanged: onDueChanged,
          ),
          if (state.hasFilters(info)) ...[
            const SizedBox(width: 4),
            TextButton(
              onPressed: () {
                onPriorityChanged(null);
                onStatusChanged(null);
                onDueChanged(null);
              },
              child: Text('Clear', style: GoogleFonts.inter(fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }
}

/// A menu item value: null means "any".
class _Choice<T> {
  const _Choice(this.value);
  final T? value;
}

class _FilterMenu<T extends Object> extends StatelessWidget {
  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;

  const _FilterMenu({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = options[value];
    final active = current != null;
    return PopupMenuButton<_Choice<T>>(
      tooltip: '$label filter',
      onSelected: (choice) => onChanged(choice.value),
      itemBuilder: (_) => [
        CheckedPopupMenuItem(
          value: _Choice<T>(null),
          checked: !active,
          child: Text('Any ${label.toLowerCase()}'),
        ),
        const PopupMenuDivider(),
        for (final e in options.entries)
          CheckedPopupMenuItem(
            value: _Choice<T>(e.key),
            checked: e.key == value,
            child: Text(e.value),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.only(left: 12, right: 6),
        decoration: BoxDecoration(
          color: active ? theme.colorScheme.secondaryContainer : null,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? theme.colorScheme.secondaryContainer
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              active ? current : label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active
                    ? theme.colorScheme.onSecondaryContainer
                    : theme.colorScheme.onSurface,
              ),
            ),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
