import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/recurrence/domain/entities/recurrence_rule.dart';
import '../../../../core/recurrence/presentation/providers/recurrence_providers.dart';
import '../../../../core/recurrence/presentation/widgets/recurrence_editor_sheet.dart';
import '../../../../core/recurrence/presentation/widgets/recurrence_summary.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/project.dart';
import '../providers/providers.dart';

class AddTaskSheet extends ConsumerStatefulWidget {
  const AddTaskSheet({super.key});

  @override
  ConsumerState<AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends ConsumerState<AddTaskSheet> {
  final _titleController = TextEditingController();
  DateTime? _reminderDate;
  TimeOfDay? _reminderTime;
  String? _selectedProjectId;
  RecurrenceRule? _recurrenceRule;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final projects = ref.watch(projectsProvider).projects;
    _selectedProjectId ??= ref.read(tasksProvider).currentProjectId;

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
            Text('New task', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              autofocus: true,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                hintText: 'Task description…',
                border: OutlineInputBorder(),
                labelText: 'Title',
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            if (projects.length > 1) ...[
              _buildProjectSection(theme, projects),
              const SizedBox(height: 16),
            ],
            _buildReminderSection(theme),
            const SizedBox(height: 12),
            _buildRepeatSection(theme),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submit,
                  child: const Text('Add task'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectSection(ThemeData theme, List<Project> projects) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Project',
          style: GoogleFonts.inter(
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
              if (id != null) setState(() => _selectedProjectId = id);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildReminderSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Reminder (optional)',
          style: GoogleFonts.inter(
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
                      : 'No reminder',
                ),
                style:
                    OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                onPressed: _pickReminderDate,
              ),
            ),
            if (_reminderDate != null)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: 'Clear reminder',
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
                        : 'No time set',
                  ),
                  style:
                      OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                  onPressed: _pickReminderTime,
                ),
              ),
              if (_reminderTime != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: 'Clear time',
                  onPressed: () => setState(() => _reminderTime = null),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildRepeatSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Repeat',
          style: GoogleFonts.inter(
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
                tooltip: 'Clear recurrence',
                onPressed: () => setState(() => _recurrenceRule = null),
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
      builder: (_) => RecurrenceEditorSheet(
        initial: _recurrenceRule,
        onSave: (rule) => setState(() => _recurrenceRule = rule),
      ),
    );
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

  DateTime? get _manualReminderAt {
    if (_reminderDate == null) return null;
    final t = _reminderTime;
    if (t != null) {
      return DateTime(
        _reminderDate!.year,
        _reminderDate!.month,
        _reminderDate!.day,
        t.hour,
        t.minute,
      );
    }
    return DateTime(
      _reminderDate!.year,
      _reminderDate!.month,
      _reminderDate!.day,
    );
  }

  void _submit() {
    final text = _titleController.text.trim();
    if (text.isEmpty) return;
    ref.read(tasksProvider.notifier).addTask(
          text,
          manualReminderAt: _manualReminderAt,
          projectIdOverride: _selectedProjectId,
          recurrenceRule: _recurrenceRule,
        );
    Navigator.pop(context);
  }
}
