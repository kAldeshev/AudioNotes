import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/design/motion.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/recurrence/domain/entities/recurrence_edit_scope.dart';
import '../../../../core/recurrence/domain/entities/recurrence_rule.dart';
import '../../../../core/recurrence/presentation/providers/recurrence_providers.dart';
import '../../../../core/recurrence/presentation/widgets/recurrence_editor_sheet.dart';
import '../../../../core/recurrence/presentation/widgets/recurrence_summary.dart';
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.task == null ? tr('New task') : tr('Edit task'),
                style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            _buildTitleField(),
            const SizedBox(height: 12),
            _buildDescriptionField(),
            const SizedBox(height: 16),
            _buildProjectSection(theme),
            const SizedBox(height: 16),
            _buildStatusSection(theme),
            const SizedBox(height: 16),
            _buildPrioritySection(theme),
            const SizedBox(height: 16),
            if (_info.hasAssignee) ...[
              _buildAssigneeSection(theme),
              const SizedBox(height: 16),
            ],
            _buildDateSection(theme),
            const SizedBox(height: 16),
            _buildCategorySection(theme),
            const SizedBox(height: 16),
            _buildReminderSection(theme),
            const SizedBox(height: 16),
            _buildRepeatSection(theme),
            const SizedBox(height: 16),
            _buildSubtasksSection(theme),
            const SizedBox(height: 24),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleField() {
    return TextField(
      controller: _titleController,
      autofocus: true,
      maxLines: 3,
      minLines: 1,
      decoration: InputDecoration(
        labelText: tr('Title'),
        border: const OutlineInputBorder(),
      ),
    );
  }

  TrackerInfo get _info => ref.watch(trackerInfoProvider(_selectedProjectId));

  Widget _buildDescriptionField() {
    return TextField(
      controller: _descriptionController,
      maxLines: 6,
      minLines: 2,
      keyboardType: TextInputType.multiline,
      decoration: InputDecoration(
        labelText: tr('Description'),
        alignLabelWithHint: true,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _buildStatusSection(ThemeData theme) {
    final info = _info;
    final chosen = info.choices.any((s) => s.name == _status) ? _status : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Status'),
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          child: DropdownButton<String>(
            value: chosen ??
                info.effectiveStatus(
                  _initial.status,
                  isCompleted: _initial.isCompleted,
                ),
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: info.choices
                .map(
                    (s) => DropdownMenuItem(value: s.name, child: Text(s.name)))
                .toList(),
            onChanged: (s) => setState(() => _status = s),
          ),
        ),
      ],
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
        Text(
          tr('Assignee'),
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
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

  Widget _buildProjectSection(ThemeData theme) {
    final projects = ref.watch(projectsProvider).projects;
    if (projects.length <= 1) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Project'),
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          child: DropdownButton<String>(
            value: _selectedProjectId,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: projects
                .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name)))
                .toList(),
            onChanged: (id) {
              if (id == null) return;
              setState(() {
                _selectedProjectId = id;
                _assigneeIds = null;
              });
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Category'),
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          child: DropdownButton<TaskCategory>(
            value: _category,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: TaskCategory.values
                .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                .toList(),
            onChanged: (c) {
              if (c != null) setState(() => _category = c);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPrioritySection(ThemeData theme) {
    final names = _info.priorities;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Priority'),
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<TaskPriority>(
          showSelectedIcon: false,
          segments: [
            for (final p in TaskPriority.values)
              if (p == TaskPriority.none ||
                  p == _priority ||
                  names.isEmpty ||
                  names.containsKey(p.name))
                ButtonSegment(
                  value: p,
                  label: Text(
                    names[p.name] ?? p.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
          ],
          selected: {_priority},
          onSelectionChanged: (s) => setState(() => _priority = s.first),
        ),
      ],
    );
  }

  Widget _buildReminderSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Reminder'),
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.notifications_outlined, size: 16),
                label: Text(
                  _reminderDate != null
                      ? DateFormatter.formatDueDate(_reminderDate!)
                      : tr('No reminder'),
                ),
                style:
                    OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                onPressed: _pickReminderDate,
              ),
            ),
            if (_reminderDate != null)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: tr('Clear reminder'),
                onPressed: () => setState(() {
                  _reminderDate = null;
                  _reminderTime = null;
                }),
              ),
          ],
        ),
        if (_reminderDate != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.access_time_rounded, size: 16),
                  label: Text(
                    _reminderTime != null
                        ? _reminderTime!.format(context)
                        : tr('No time set'),
                  ),
                  style:
                      OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                  onPressed: _pickReminderTime,
                ),
              ),
              if (_reminderTime != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: tr('Clear time'),
                  onPressed: () => setState(() => _reminderTime = null),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildDateSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Due date'),
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today_rounded, size: 16),
                label: Text(
                  _dueDate != null
                      ? DateFormatter.formatDueDate(_dueDate!)
                      : tr('No due date'),
                ),
                style:
                    OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                onPressed: _pickDate,
              ),
            ),
            if (_dueDate != null)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: tr('Clear date'),
                onPressed: () => setState(() {
                  _dueDate = null;
                  _dueTime = null;
                }),
              ),
          ],
        ),
        if (_dueDate != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.access_time_rounded, size: 16),
                  label: Text(
                    _dueTime != null
                        ? _dueTime!.format(context)
                        : tr('No time set'),
                  ),
                  style:
                      OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                  onPressed: _pickTime,
                ),
              ),
              if (_dueTime != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: tr('Clear time'),
                  onPressed: () => setState(() => _dueTime = null),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSubtasksSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              tr('Subtasks'),
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(tr('Add')),
              onPressed: _addSubtask,
            ),
          ],
        ),
        if (_subtasks.isNotEmpty)
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            onReorderItem: _reorderSubtask,
            children: [
              for (int i = 0; i < _subtasks.length; i++)
                _buildSubtaskRow(i, theme),
            ],
          ),
      ],
    );
  }

  Widget _buildSubtaskRow(int index, ThemeData theme) {
    final s = _subtasks[index];
    return Row(
      key: ValueKey(s.id),
      children: [
        ReorderableDragStartListener(
          index: index,
          child: Icon(
            Icons.drag_handle_rounded,
            size: 20,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => _toggleSubtask(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 17,
            height: 17,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: s.isCompleted
                  ? theme.colorScheme.primary.withValues(alpha: 0.65)
                  : Colors.transparent,
              border: Border.all(
                color: s.isCompleted
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline.withValues(alpha: 0.55),
                width: 1.5,
              ),
            ),
            child: s.isCompleted
                ? Icon(Icons.check_rounded,
                    size: 9, color: theme.colorScheme.onPrimary)
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: s.controller,
            style: TextStyle(
              fontSize: 14,
              decoration: s.isCompleted ? TextDecoration.lineThrough : null,
              color: s.isCompleted
                  ? theme.colorScheme.onSurface.withValues(alpha: 0.4)
                  : theme.colorScheme.onSurface,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: tr('Subtask…'),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close_rounded, size: 16),
          onPressed: () => _deleteSubtask(index),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  Widget _buildRepeatSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Repeat'),
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.repeat_rounded, size: 16),
                label: Text(_recurrenceRule == null ? 'No repeat' : 'Repeats'),
                style:
                    OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                onPressed: _openRecurrenceEditor,
              ),
            ),
            if (_recurrenceRule != null)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: tr('Clear recurrence'),
                onPressed: () => setState(() {
                  _recurrenceRule = null;
                  _recurrenceChanged = true;
                }),
              ),
          ],
        ),
        if (_recurrenceRule != null) ...[
          const SizedBox(height: 4),
          RecurrenceSummary(
              rrule:
                  ref.read(rruleGeneratorProvider).generate(_recurrenceRule!)),
        ],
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

  Widget _buildActions() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(tr('Cancel')),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.task == null ? 'Add task' : 'Save'),
        ),
      ],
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
    setState(() {
      _subtasks.add(_EditableSubtask(
        id: const Uuid().v4(),
        controller: TextEditingController(),
        isCompleted: false,
      ));
    });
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Title cannot be empty'))),
      );
      return;
    }

    for (int i = 0; i < _subtasks.length; i++) {
      if (_subtasks[i].controller.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(tr('Subtask {0} cannot be empty', {'0': i + 1}))),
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
