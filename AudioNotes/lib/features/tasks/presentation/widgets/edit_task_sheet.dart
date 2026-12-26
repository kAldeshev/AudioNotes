import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/design/grouped.dart';
import '../../../../core/design/motion.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/recurrence/domain/entities/recurrence_edit_scope.dart';
import '../../../../core/recurrence/domain/entities/recurrence_rule.dart';
import '../../../../core/recurrence/presentation/providers/recurrence_providers.dart';
import '../../../../core/recurrence/presentation/widgets/recurrence_editor_sheet.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../../notion_sync/presentation/providers/notion_providers.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/subtask.dart';
import '../../domain/entities/task.dart';
import '../../domain/entities/task_category.dart';
import '../providers/providers.dart';

/// Creates a task, or edits [task] when given.
class EditTaskSheet extends ConsumerStatefulWidget {
  final Task? task;

  const EditTaskSheet({super.key, this.task});

  /// Opens the form as a bottom sheet on the grouped background.
  static Future<void> show(BuildContext context, {Task? task}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // In the dark, a raised surface is lighter than the black page.
    final dark = theme.brightness == Brightness.dark;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // The form draws a slimmer handle, to leave more room for itself.
      showDragHandle: false,
      backgroundColor: dark ? scheme.surfaceContainerLow : scheme.surface,
      sheetAnimationStyle: AppMotion.sheet,
      builder: (context) => Theme(
        data: dark
            ? theme.copyWith(
                cardTheme: theme.cardTheme
                    .copyWith(color: scheme.surfaceContainerHigh),
              )
            : theme,
        child: EditTaskSheet(task: task),
      ),
    );
  }

  @override
  ConsumerState<EditTaskSheet> createState() => _EditTaskSheetState();
}

class _EditTaskSheetState extends ConsumerState<EditTaskSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final Task _initial;
  String? _status; // null until chosen
  List<String>? _assigneeIds;
  bool _recurrenceChanged = false;
  late TaskPriority _priority;
  late TaskCategory _category;
  late String _selectedProjectId;
  DateTime? _dueDate;
  TimeOfDay? _dueTime;
  DateTime? _reminderDate;
  TimeOfDay? _reminderTime;
  late List<_EditableSubtask> _subtasks;
  RecurrenceRule? _recurrenceRule;
  bool _saving = false;

  /// What keeps the task from being saved, shown under the header.
  String? _error;

  @override
  void initState() {
    super.initState();
    _initial = widget.task ??
        Task(
          id: '',
          title: '',
          isCompleted: false,
          createdAt: DateTime.now(),
          projectId: ref.read(tasksProvider).currentProjectId,
        );
    _descriptionController = TextEditingController(text: _initial.description);
    _recurrenceRule = ref.read(rruleParserProvider).parse(_initial.rrule);
    _titleController = TextEditingController(text: _initial.title);
    _priority = _initial.priority;
    _category = _initial.category;
    _selectedProjectId = _initial.projectId;

    final d = _initial.dueDate;
    if (d != null) {
      _dueDate = DateTime(d.year, d.month, d.day);
      _dueTime = (d.hour != 0 || d.minute != 0)
          ? TimeOfDay(hour: d.hour, minute: d.minute)
          : null;
    }

    final r = _initial.reminderAt;
    if (r != null) {
      _reminderDate = DateTime(r.year, r.month, r.day);
      _reminderTime = (r.hour != 0 || r.minute != 0)
          ? TimeOfDay(hour: r.hour, minute: r.minute)
          : null;
    }

    _subtasks = _initial.subtasks
        .map((s) => _EditableSubtask(
              id: s.id,
              controller: TextEditingController(text: s.title),
              isCompleted: s.isCompleted,
            ))
        .toList();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    for (final s in _subtasks) {
      s.controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const gap = SizedBox(height: Space.lg);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 5,
              margin: const EdgeInsets.only(top: 8, bottom: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.outline.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          // Outside the scroll view, so Cancel and Done never scroll away.
          _buildHeader(theme),
          if (_error != null) _buildError(theme, _error!),
          Flexible(
            child: ScrollEdgeFade(
              bottom: 0,
              child: SingleChildScrollView(
                // Also keeps the text cursor's handle off the header.
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  Space.md,
                  Space.sm,
                  Space.md,
                  MediaQuery.paddingOf(context).bottom + Space.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GroupedCard(
                      children: [
                        _buildTitleField(theme),
                        _buildDescriptionField(),
                      ],
                    ),
                    gap,
                    GroupedCard(
                      children: [
                        _buildDateRow(),
                        if (_dueDate != null) _buildTimeRow(),
                        _buildReminderRow(),
                        if (_reminderDate != null) _buildReminderTimeRow(),
                        _buildRepeatRow(),
                      ],
                    ),
                    gap,
                    _buildPrioritySection(),
                    gap,
                    GroupedCard(
                      children: [
                        if (ref.watch(projectsProvider).projects.length > 1)
                          _buildProjectRow(),
                        _buildStatusRow(),
                        _buildCategoryRow(),
                      ],
                    ),
                    if (_info.hasAssignee) ...[
                      gap,
                      _buildAssigneeSection(theme),
                    ],
                    gap,
                    _buildSubtasksSection(theme),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(ThemeData theme, String message) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.lg, Space.xxs, Space.lg, 0),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.error),
        ),
      ),
    );
  }

  /// A text field that is a row of a card, without a box of its own.
  InputDecoration _plain(String hint) => InputDecoration(
        hintText: hint,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: Space.sm,
        ),
      );

  Widget _buildTitleField(ThemeData theme) {
    return TextField(
      controller: _titleController,
      autofocus: true,
      maxLines: 3,
      minLines: 1,
      style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
      decoration: _plain(tr('What needs doing?')),
    );
  }

  TrackerInfo get _info => ref.watch(trackerInfoProvider(_selectedProjectId));

  Widget _buildDescriptionField() {
    return TextField(
      controller: _descriptionController,
      maxLines: 6,
      minLines: 2,
      keyboardType: TextInputType.multiline,
      decoration: _plain(tr('Enter task description')),
    );
  }

  Widget _buildStatusRow() {
    final info = _info;
    final chosen = info.choices.any((s) => s.name == _status) ? _status : null;
    return _ChoiceRow<String>(
      icon: Icons.flag_outlined,
      label: tr('Status'),
      value: chosen ??
          info.effectiveStatus(
            _initial.status,
            isCompleted: _initial.isCompleted,
          ),
      options: {for (final s in info.choices) s.name: s.name},
      onChanged: (s) => setState(() => _status = s),
    );
  }

  Widget _buildProjectRow() {
    return _ChoiceRow<String>(
      icon: Icons.folder_outlined,
      label: tr('Project'),
      value: _selectedProjectId,
      options: {
        for (final p in ref.watch(projectsProvider).projects) p.id: p.name,
      },
      onChanged: (id) => setState(() {
        _selectedProjectId = id;
        _assigneeIds = null;
      }),
    );
  }

  Widget _buildCategoryRow() {
    return _ChoiceRow<TaskCategory>(
      icon: Icons.sell_outlined,
      label: tr('Category'),
      value: _category,
      options: {for (final c in TaskCategory.values) c: c.label},
      onChanged: (c) => setState(() => _category = c),
    );
  }

  Widget _buildAssigneeSection(ThemeData theme) {
    final info = _info;
    final selected = _assigneeIds ??
        (_selectedProjectId == _initial.projectId
            ? _initial.assigneeIds
            : null) ??
        [if (info.ownerId != null) info.ownerId!];
    final ids = {...info.people.keys, ...selected}.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(tr('Assignee')),
        Wrap(
          spacing: 8,
          children: [
            for (final id in ids)
              FilterChip(
                label: Text(info.people[id] ?? tr('Notion user')),
                selected: selected.contains(id),
                onSelected: (on) => setState(() => _assigneeIds = [
                      ...selected.where((s) => s != id),
                      if (on) id,
                    ]),
              ),
          ],
        ),
        if (info.people.isEmpty)
          Text(
            tr('To see names, allow the Notion integration to read user '
                'information, then sync.'),
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }

  Widget _buildPrioritySection() {
    final names = _info.priorities;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(tr('Priority')),
        SlidingSegments<TaskPriority>(
          segments: {
            for (final p in TaskPriority.values)
              if (p == TaskPriority.none ||
                  p == _priority ||
                  names.isEmpty ||
                  names.containsKey(p.name))
                p: names[p.name] ?? p.label,
          },
          selected: _priority,
          onChanged: (p) => setState(() => _priority = p),
        ),
      ],
    );
  }

  Widget _buildDateRow() {
    final date = _dueDate;
    return _ValueRow(
      icon: Icons.calendar_today_rounded,
      label: tr('Due date'),
      value: date == null ? null : DateFormatter.formatDueDate(date),
      placeholder: tr('No due date'),
      onTap: _pickDate,
      clearLabel: tr('Clear date'),
      onClear: () => setState(() {
        _dueDate = null;
        _dueTime = null;
      }),
    );
  }

  Widget _buildTimeRow() {
    return _ValueRow(
      icon: Icons.access_time_rounded,
      label: tr('Time'),
      value: _dueTime?.format(context),
      placeholder: tr('No time set'),
      onTap: _pickTime,
      clearLabel: tr('Clear time'),
      onClear: () => setState(() => _dueTime = null),
    );
  }

  Widget _buildReminderRow() {
    final date = _reminderDate;
    return _ValueRow(
      icon: Icons.notifications_outlined,
      label: tr('Reminder'),
      value: date == null ? null : DateFormatter.formatDueDate(date),
      placeholder: tr('No reminder'),
      onTap: _pickReminderDate,
      clearLabel: tr('Clear reminder'),
      onClear: () => setState(() {
        _reminderDate = null;
        _reminderTime = null;
      }),
    );
  }

  Widget _buildReminderTimeRow() {
    return _ValueRow(
      icon: Icons.access_time_rounded,
      label: tr('Reminder time'),
      value: _reminderTime?.format(context),
      placeholder: tr('No time set'),
      onTap: _pickReminderTime,
      clearLabel: tr('Clear time'),
      onClear: () => setState(() => _reminderTime = null),
    );
  }

  Widget _buildRepeatRow() {
    final rule = _recurrenceRule;
    return _ValueRow(
      icon: Icons.repeat_rounded,
      label: tr('Repeat'),
      value: rule == null
          ? null
          : ref.read(rruleGeneratorProvider).humanReadable(rule),
      placeholder: tr('None'),
      onTap: _openRecurrenceEditor,
      clearLabel: tr('Clear recurrence'),
      onClear: () => setState(() {
        _recurrenceRule = null;
        _recurrenceChanged = true;
      }),
    );
  }

  Widget _buildSubtasksSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _sectionLabel(tr('Subtasks'))),
            TextButton.icon(
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(tr('Add')),
              onPressed: _addSubtask,
            ),
          ],
        ),
        if (_subtasks.isNotEmpty)
          GroupedCard(
            children: [
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: _reorderSubtask,
                children: [
                  for (int i = 0; i < _subtasks.length; i++)
                    _buildSubtaskRow(i, theme),
                ],
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildSubtaskRow(int index, ThemeData theme) {
    final s = _subtasks[index];
    final scheme = theme.colorScheme;
    return Row(
      key: ValueKey(s.id),
      children: [
        Semantics(
          button: true,
          checked: s.isCompleted,
          child: InkResponse(
            radius: 22,
            onTap: () => _toggleSubtask(index),
            child: SizedBox.square(
              dimension: 48,
              child: Center(
                child: AnimatedContainer(
                  duration: AppMotion.duration,
                  curve: AppMotion.curve,
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: s.isCompleted ? scheme.primary : Colors.transparent,
                    border: Border.all(
                      color: s.isCompleted ? scheme.primary : scheme.outline,
                      width: 1.6,
                    ),
                  ),
                  child: s.isCompleted
                      ? Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: scheme.onPrimary,
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: TextField(
            controller: s.controller,
            style: theme.textTheme.bodyLarge?.copyWith(
              decoration: s.isCompleted ? TextDecoration.lineThrough : null,
              color: s.isCompleted ? scheme.onSurfaceVariant : null,
            ),
            decoration: _plain(tr('Subtask…')).copyWith(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: Space.sm),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close_rounded, size: 18),
          color: scheme.onSurfaceVariant,
          tooltip: tr('Delete'),
          onPressed: () => _deleteSubtask(index),
        ),
        ReorderableDragStartListener(
          index: index,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 12, 12),
            child: Icon(
              Icons.drag_handle_rounded,
              size: 22,
              color: scheme.outline,
            ),
          ),
        ),
      ],
    );
  }

  void _openRecurrenceEditor() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: AppMotion.sheet,
      builder: (_) => RecurrenceEditorSheet(
        initial: _recurrenceRule,
        onSave: (rule) => setState(() {
          _recurrenceRule = rule;
          _recurrenceChanged = true;
        }),
      ),
    );
  }

  Widget _sectionLabel(String text) => SectionHeader(
        text,
        padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.xs),
      );

  Widget _buildHeader(ThemeData theme) {
    final row = Row(
      children: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(tr('Cancel')),
        ),
        Expanded(
          child: Text(
            widget.task == null ? tr('New task') : tr('Edit task'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        TextButton(
          onPressed: _saving ? null : _save,
          style: TextButton.styleFrom(
            textStyle: theme.textTheme.labelLarge
                ?.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(tr('Done')),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.xs),
      child: row,
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime ?? TimeOfDay.now(),
    );
    if (picked != null) setState(() => _dueTime = picked);
  }

  Future<void> _pickReminderDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _reminderDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _reminderDate = picked);
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime ?? TimeOfDay.now(),
    );
    if (picked != null) setState(() => _reminderTime = picked);
  }

  void _addSubtask() {
    final subtask = _EditableSubtask(
      id: const Uuid().v4(),
      controller: TextEditingController(),
      isCompleted: false,
    );
    final onTop = ref.read(newSubtasksOnTopProvider);
    setState(() => _subtasks.insert(onTop ? 0 : _subtasks.length, subtask));
  }

  void _deleteSubtask(int index) {
    _subtasks[index].controller.dispose();
    setState(() => _subtasks.removeAt(index));
  }

  void _toggleSubtask(int index) {
    setState(
        () => _subtasks[index].isCompleted = !_subtasks[index].isCompleted);
  }

  void _reorderSubtask(int index, int newIndex) {
    setState(() {
      final item = _subtasks.removeAt(index);
      _subtasks.insert(newIndex, item);
    });
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = tr('Title cannot be empty'));
      return;
    }

    for (int i = 0; i < _subtasks.length; i++) {
      if (_subtasks[i].controller.text.trim().isEmpty) {
        setState(
          () => _error = tr('Subtask {0} cannot be empty', {'0': i + 1}),
        );
        return;
      }
    }

    DateTime? finalDueDate;
    if (_dueDate != null) {
      final t = _dueTime;
      finalDueDate = t != null
          ? DateTime(
              _dueDate!.year, _dueDate!.month, _dueDate!.day, t.hour, t.minute)
          : _dueDate;
    }

    DateTime? finalReminderAt;
    if (_reminderDate != null) {
      final t = _reminderTime;
      finalReminderAt = t != null
          ? DateTime(_reminderDate!.year, _reminderDate!.month,
              _reminderDate!.day, t.hour, t.minute)
          : DateTime(
              _reminderDate!.year, _reminderDate!.month, _reminderDate!.day);
    }

    final subtasks = _subtasks
        .map((s) => Subtask(
              id: s.id,
              title: s.controller.text.trim(),
              isCompleted: s.isCompleted,
            ))
        .toList();

    // Build rrule string from the current _recurrenceRule
    final rruleGenerator = ref.read(rruleGeneratorProvider);
    final newRrule = _recurrenceRule != null
        ? rruleGenerator.generate(_recurrenceRule!)
        : null;

    // Sync may have updated the task while the sheet was open.
    final source = ref
            .read(tasksProvider)
            .tasks
            .where((t) => t.id == _initial.id)
            .firstOrNull ??
        _initial;
    var updated = source.copyWith(
      title: title,
      description: _descriptionController.text.trim(),
      category: _category,
      priority: _priority,
      dueDate: finalDueDate,
      reminderAt: finalReminderAt,
      subtasks: subtasks,
      projectId: _selectedProjectId,
      isRecurring: _recurrenceRule != null,
      rrule: newRrule,
    );

    if (_assigneeIds != null) {
      updated = updated.copyWith(assigneeIds: _assigneeIds);
    } else if (_selectedProjectId != _initial.projectId) {
      // People belong to a database: the new one gets its own default.
      updated = updated.copyWith(assigneeIds: null);
    }
    final info = ref.read(trackerInfoProvider(_selectedProjectId));
    if (_status != null && info.choices.any((s) => s.name == _status)) {
      final done = info.isDone(_status);
      updated = updated.copyWith(status: _status);
      if (done != updated.isCompleted) {
        updated = updated.copyWith(
          isCompleted: done,
          completedAt: done ? DateTime.now() : null,
        );
      }
    }

    if (widget.task == null) {
      unawaited(ref.read(tasksProvider.notifier).addTask(
            title,
            draft: updated,
            projectIdOverride: _selectedProjectId,
            recurrenceRule: _recurrenceRule,
          ));
      Navigator.pop(context);
      return;
    }

    // Clear recurrence fields if rule was removed
    if (_recurrenceRule == null && _initial.isRecurring) {
      updated = updated.copyWith(
        isRecurring: false,
        rrule: null,
        recurrenceExceptions: [],
      );
    }

    RecurrenceEditScope? editScope;
    // Scheduled instances are separate tasks already.
    if ((_initial.isRecurring && _initial.recurrenceAt == null) ||
        _initial.isOccurrence) {
      editScope = await _showEditScopeDialog();
      if (editScope == null) {
        setState(() => _saving = false);
        return;
      }
    }

    setState(() => _saving = true);
    await ref.read(tasksProvider.notifier).saveTask(
          updated,
          editScope: editScope,
          recurrenceChanged: _recurrenceChanged,
        );
    if (mounted) Navigator.pop(context);
  }

  Future<RecurrenceEditScope?> _showEditScopeDialog() {
    return showDialog<RecurrenceEditScope>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Edit recurring task')),
        content: Text(tr('Which occurrences do you want to change?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Cancel')),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(ctx, RecurrenceEditScope.thisOccurrence),
            child: Text(tr('This occurrence')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, RecurrenceEditScope.entireSeries),
            child: Text(tr('Entire series')),
          ),
        ],
      ),
    );
  }
}

class _EditableSubtask {
  final String id;
  final TextEditingController controller;
  bool isCompleted;

  _EditableSubtask({
    required this.id,
    required this.controller,
    required this.isCompleted,
  });
}

/// Icon and name of a form row on the left, its value on the right.
class _FormRow extends StatelessWidget {
  const _FormRow({
    required this.icon,
    required this.label,
    required this.child,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Row(
          children: [
            const SizedBox(width: Space.md),
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: Space.sm),
            Text(label, style: theme.textTheme.bodyLarge),
            const SizedBox(width: Space.sm),
            Expanded(child: child),
            trailing ?? const SizedBox(width: Space.md),
          ],
        ),
      ),
    );
  }
}

/// A row whose value is picked in a dialog and can be cleared.
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
    required this.clearLabel,
    required this.onClear,
  });

  final IconData icon;
  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final String clearLabel;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _FormRow(
      icon: icon,
      label: label,
      onTap: onTap,
      trailing: value == null
          ? null
          : IconButton(
              icon: const Icon(Icons.cancel_rounded, size: 20),
              color: scheme.outline,
              tooltip: clearLabel,
              onPressed: onClear,
            ),
      child: Text(
        value ?? placeholder,
        textAlign: TextAlign.end,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: value == null ? scheme.onSurfaceVariant : scheme.primary,
        ),
      ),
    );
  }
}

/// A row with a drop-down of [options].
class _ChoiceRow<T extends Object> extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _FormRow(
      icon: icon,
      label: label,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          alignment: AlignmentDirectional.centerEnd,
          borderRadius: BorderRadius.circular(Radii.card),
          icon: Icon(
            Icons.unfold_more_rounded,
            size: 18,
            color: theme.colorScheme.outline,
          ),
          style: theme.textTheme.bodyLarge,
          items: [
            for (final e in options.entries)
              DropdownMenuItem(
                value: e.key,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  e.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}
