import 'package:flutter/material.dart';

import '../../../../core/design/motion.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../domain/entities/priority.dart';
import '../state/tasks_state.dart';

/// Drop-down filters by priority, status and due date; each allows several
/// values at once. Priority and status
/// names come from the project's Notion database when it is connected.
class TaskFilterBar extends StatelessWidget {
  final TasksState state;
  final TrackerInfo info;
  final ValueChanged<Set<TaskPriority>> onPriorityChanged;
  final ValueChanged<Set<String>> onStatusChanged;
  final ValueChanged<Set<DueFilter>> onDueChanged;

  /// Shown after the filters, outside the scrolling part (the sort button).
  final Widget? trailing;

  const TaskFilterBar({
    super.key,
    required this.state,
    required this.info,
    required this.onPriorityChanged,
    required this.onStatusChanged,
    required this.onDueChanged,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    const priorities = [
      TaskPriority.high,
      TaskPriority.medium,
      TaskPriority.low,
      TaskPriority.none,
    ];
    final filters = SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          _FilterMenu<TaskPriority>(
            label: tr('Priority'),
            selected: state.priorityFilter,
            options: {
              for (final p in priorities)
                p: p == TaskPriority.none
                    ? tr('No priority')
                    : info.priorities[p.name] ?? p.label,
            },
            onChanged: onPriorityChanged,
          ),
          const SizedBox(width: 8),
          _FilterMenu<String>(
            label: tr('Status'),
            selected: state.statusFilterFor(info),
            options: {for (final s in info.choices) s.name: s.name},
            onChanged: onStatusChanged,
          ),
          const SizedBox(width: 8),
          _FilterMenu<DueFilter>(
            label: tr('Due'),
            selected: state.dueFilter,
            options: {for (final d in DueFilter.values) d: d.label},
            onChanged: onDueChanged,
          ),
          if (state.hasFilters(info)) ...[
            const SizedBox(width: 4),
            TextButton(
              onPressed: () {
                onPriorityChanged(const {});
                onStatusChanged(const {});
                onDueChanged(const {});
              },
              child: Text(tr('Clear'), style: const TextStyle(fontSize: 12)),
            ),
          ],
        ],
      ),
    );
    final end = trailing;
    if (end == null) return filters;
    return Row(
      children: [
        Expanded(child: filters),
        Padding(padding: const EdgeInsets.only(right: 4), child: end),
      ],
    );
  }
}

/// A drop-down with a check box per option. The menu stays open while
/// options are ticked; nothing ticked means "any".
class _FilterMenu<T extends Object> extends StatelessWidget {
  final String label;
  final Set<T> selected;
  final Map<T, String> options;
  final ValueChanged<Set<T>> onChanged;

  const _FilterMenu({
    super.key,
    required this.label,
    required this.selected,
    required this.options,
    required this.onChanged,
  });

  void _toggle(T option) => onChanged(
        selected.contains(option)
            ? ({...selected}..remove(option))
            : {...selected, option},
      );

  String _title() {
    final names = [
      for (final e in options.entries)
        if (selected.contains(e.key)) e.value,
    ];
    return switch (names.length) {
      0 => label,
      1 => names.single,
      _ => '${names.first} +${names.length - 1}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = options.keys.any(selected.contains);
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: Icon(
            active ? Icons.check_box_outline_blank : Icons.check_box,
            size: 20,
          ),
          onPressed: () => onChanged(const {}),
          child: Text(tr('Any {0}', {'0': label.toLowerCase()})),
        ),
        const Divider(height: 1),
        for (final e in options.entries)
          CheckboxMenuButton(
            value: selected.contains(e.key),
            closeOnActivate: false,
            onChanged: (_) => _toggle(e.key),
            child: Text(e.value),
          ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: tr('{0} filter', {'0': label}),
        child: Pressable(
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.control),
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
            child: Container(
              height: 36,
              padding: const EdgeInsets.only(left: 12, right: 6),
              decoration: BoxDecoration(
                color: active
                    ? theme.colorScheme.primaryContainer
                    : theme.cardTheme.color,
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _title(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active
                          ? theme.colorScheme.onPrimaryContainer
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
          ),
        ),
      ),
    );
  }
}
