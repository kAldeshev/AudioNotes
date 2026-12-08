import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../domain/entities/recurrence_frequency.dart';
import '../../domain/entities/recurrence_rule.dart';
import '../../domain/entities/rrule_weekday.dart';
import '../providers/recurrence_providers.dart';

class RecurrenceEditorSheet extends ConsumerStatefulWidget {
  const RecurrenceEditorSheet({
    super.key,
    this.initial,
    required this.onSave,
  });

  final RecurrenceRule? initial;
  final void Function(RecurrenceRule?) onSave;

  @override
  ConsumerState<RecurrenceEditorSheet> createState() =>
      _RecurrenceEditorSheetState();
}

class _RecurrenceEditorSheetState extends ConsumerState<RecurrenceEditorSheet> {
  // null = "None" preset
  RecurrenceFrequency? _frequency;
  int _interval = 1;
  final Set<RRuleWeekday> _byWeekDays = {};

  // Monthly
  bool _useNthWeekday = false;
  int _byMonthDay = 1;
  int _bySetPos = 1;
  RRuleWeekday _bySetPosDay = RRuleWeekday.monday;

  // Yearly
  int _byMonth = 1;
  int _yearlyDay = 1;

  // Start
  DateTime? _startDate;
  TimeOfDay? _createAt;

  // End condition
  _EndCondition _endCondition = _EndCondition.never;
  DateTime? _until;
  int _count = 1;

  late final TextEditingController _intervalCtrl;
  late final TextEditingController _countCtrl;
  late final TextEditingController _monthDayCtrl;
  late final TextEditingController _yearlyDayCtrl;

  @override
  void initState() {
    super.initState();
    _loadFromRule(widget.initial);
    _intervalCtrl = TextEditingController(text: _interval.toString());
    _countCtrl = TextEditingController(text: _count.toString());
    _monthDayCtrl = TextEditingController(text: _byMonthDay.toString());
    _yearlyDayCtrl = TextEditingController(text: _yearlyDay.toString());
  }

  void _loadFromRule(RecurrenceRule? rule) {
    if (rule == null) return;
    _frequency = rule.frequency;
    _interval = rule.interval;
    if (rule.byWeekDays.isNotEmpty) {
      _byWeekDays.addAll(rule.byWeekDays);
    }
    if (rule.bySetPos != null && rule.byWeekDays.isNotEmpty) {
      _useNthWeekday = true;
      _bySetPos = rule.bySetPos!;
      _bySetPosDay = rule.byWeekDays.first;
    }
    if (rule.byMonthDay != null) {
      _byMonthDay = rule.byMonthDay!;
      _yearlyDay = rule.byMonthDay!;
    }
    _startDate = rule.startDate;
    if (rule.atHour != null) {
      _createAt = TimeOfDay(hour: rule.atHour!, minute: rule.atMinute ?? 0);
    }
    if (rule.byMonth != null) _byMonth = rule.byMonth!;
    if (rule.count != null) {
      _endCondition = _EndCondition.count;
      _count = rule.count!;
    } else if (rule.until != null) {
      _endCondition = _EndCondition.until;
      _until = rule.until;
    }
  }

  @override
  void dispose() {
    _intervalCtrl.dispose();
    _countCtrl.dispose();
    _monthDayCtrl.dispose();
    _yearlyDayCtrl.dispose();
    super.dispose();
  }

  RecurrenceRule? _buildRule() {
    if (_frequency == null) return null;
    final interval = int.tryParse(_intervalCtrl.text) ?? 1;

    List<RRuleWeekday> byWeekDays = [];
    int? byMonthDay;
    int? bySetPos;
    int? byMonth;
    DateTime? until;
    int? count;

    switch (_frequency!) {
      case RecurrenceFrequency.weekly:
        byWeekDays = _byWeekDays.toList();
      case RecurrenceFrequency.monthly:
        if (_useNthWeekday) {
          bySetPos = _bySetPos;
          byWeekDays = [_bySetPosDay];
        } else {
          byMonthDay = int.tryParse(_monthDayCtrl.text) ?? _byMonthDay;
        }
      case RecurrenceFrequency.yearly:
        byMonth = _byMonth;
        byMonthDay = int.tryParse(_yearlyDayCtrl.text) ?? _yearlyDay;
      case RecurrenceFrequency.daily:
        break;
    }

    switch (_endCondition) {
      case _EndCondition.until:
        until = _until;
      case _EndCondition.count:
        count = int.tryParse(_countCtrl.text) ?? _count;
      case _EndCondition.never:
        break;
    }

    return RecurrenceRule(
      frequency: _frequency!,
      interval: interval < 1 ? 1 : interval,
      byWeekDays: byWeekDays,
      byMonthDay: byMonthDay,
      bySetPos: bySetPos,
      byMonth: byMonth,
      until: until,
      count: count == null || count >= 1 ? count : 1,
      startDate: _startDate,
      atHour: _createAt?.hour,
      atMinute: _createAt?.minute,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rule = _buildRule();
    final generator = ref.watch(rruleGeneratorProvider);
    final preview =
        rule != null ? generator.humanReadable(rule) : 'Does not repeat';

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            _SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Row(
                children: [
                  Text(tr('Repeat'),
                      style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(tr('Cancel')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      widget.onSave(_buildRule());
                      Navigator.pop(context);
                    },
                    child: Text(tr('Save')),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                children: [
                  // ── Preset chips ──────────────────────────────────────────
                  _PresetRow(
                    selected: _frequency,
                    onChanged: (f) => setState(() {
                      _frequency = f;
                      if (f == RecurrenceFrequency.weekly &&
                          _byWeekDays.isEmpty) {
                        // default to today's weekday
                        _byWeekDays.add(RRuleWeekday.fromDartWeekday(
                            DateTime.now().weekday));
                      }
                    }),
                  ),
                  if (_frequency != null) ...[
                    const SizedBox(height: 16),
                    // ── Interval ──────────────────────────────────────────
                    _IntervalRow(
                      frequency: _frequency!,
                      controller: _intervalCtrl,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    // ── Frequency-specific detail ─────────────────────────
                    if (_frequency == RecurrenceFrequency.weekly)
                      _WeekdayPicker(
                        selected: _byWeekDays,
                        onToggle: (d) => setState(() {
                          if (_byWeekDays.contains(d)) {
                            _byWeekDays.remove(d);
                          } else {
                            _byWeekDays.add(d);
                          }
                        }),
                      ),
                    if (_frequency == RecurrenceFrequency.monthly)
                      _MonthlyDetail(
                        useNthWeekday: _useNthWeekday,
                        byMonthDayCtrl: _monthDayCtrl,
                        bySetPos: _bySetPos,
                        bySetPosDay: _bySetPosDay,
                        onToggleMode: (v) => setState(() => _useNthWeekday = v),
                        onSetPosChanged: (v) => setState(() => _bySetPos = v),
                        onSetPosDayChanged: (v) =>
                            setState(() => _bySetPosDay = v),
                        onMonthDayChanged: (_) => setState(() {}),
                      ),
                    if (_frequency == RecurrenceFrequency.yearly)
                      _YearlyDetail(
                        byMonth: _byMonth,
                        dayCtrl: _yearlyDayCtrl,
                        onMonthChanged: (v) => setState(() => _byMonth = v),
                        onDayChanged: (_) => setState(() {}),
                      ),
                    const SizedBox(height: 16),
                    // ── Start ─────────────────────────────────────────────
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(tr('Starts')),
                      trailing: Text(_startDate == null
                          ? tr('On the due date')
                          : MaterialLocalizations.of(context)
                              .formatMediumDate(_startDate!)),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _startDate ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2045),
                        );
                        if (picked != null) {
                          setState(() => _startDate = picked);
                        }
                      },
                      onLongPress: () => setState(() => _startDate = null),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(tr('Create task at')),
                      trailing: Text(_createAt?.format(context) ?? '00:00'),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime:
                              _createAt ?? const TimeOfDay(hour: 0, minute: 0),
                        );
                        if (picked != null) setState(() => _createAt = picked);
                      },
                    ),
                    const SizedBox(height: 8),
                    // ── End condition ─────────────────────────────────────
                    _EndConditionPicker(
                      condition: _endCondition,
                      until: _until,
                      countCtrl: _countCtrl,
                      onConditionChanged: (c) =>
                          setState(() => _endCondition = c),
                      onUntilPicked: (d) => setState(() => _until = d),
                      onCountChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 16),
                  ],
                  // ── Preview ───────────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.repeat_rounded,
                            size: 16, color: cs.onSurfaceVariant),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            preview,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _SheetHandle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _PresetRow extends StatelessWidget {
  const _PresetRow({required this.selected, required this.onChanged});

  final RecurrenceFrequency? selected;
  final void Function(RecurrenceFrequency?) onChanged;

  @override
  Widget build(BuildContext context) {
    final presets = <(String, RecurrenceFrequency?)>[
      (tr('None'), null),
      (tr('Daily'), RecurrenceFrequency.daily),
      (tr('Weekly'), RecurrenceFrequency.weekly),
      (tr('Monthly'), RecurrenceFrequency.monthly),
      (tr('Yearly'), RecurrenceFrequency.yearly),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: presets.map((p) {
          final (label, freq) = p;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: selected == freq,
              onSelected: (_) => onChanged(freq),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _IntervalRow extends StatelessWidget {
  const _IntervalRow({
    required this.frequency,
    required this.controller,
    required this.onChanged,
  });

  final RecurrenceFrequency frequency;
  final TextEditingController controller;
  final void Function(String) onChanged;

  @override
  Widget build(BuildContext context) {
    final unitLabel = switch (frequency) {
      RecurrenceFrequency.daily => 'day(s)',
      RecurrenceFrequency.weekly => 'week(s)',
      RecurrenceFrequency.monthly => 'month(s)',
      RecurrenceFrequency.yearly => 'year(s)',
    };

    return Row(
      children: [
        Text(tr('Every')),
        const SizedBox(width: 8),
        SizedBox(
          width: 56,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              isDense: true,
            ),
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: 8),
        Text(unitLabel),
      ],
    );
  }
}

class _WeekdayPicker extends StatelessWidget {
  const _WeekdayPicker({required this.selected, required this.onToggle});

  final Set<RRuleWeekday> selected;
  final void Function(RRuleWeekday) onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      children: RRuleWeekday.values.map((day) {
        return FilterChip(
          label: Text(day.shortLabel),
          selected: selected.contains(day),
          onSelected: (_) => onToggle(day),
        );
      }).toList(),
    );
  }
}

class _MonthlyDetail extends StatelessWidget {
  const _MonthlyDetail({
    required this.useNthWeekday,
    required this.byMonthDayCtrl,
    required this.bySetPos,
    required this.bySetPosDay,
    required this.onToggleMode,
    required this.onSetPosChanged,
    required this.onSetPosDayChanged,
    required this.onMonthDayChanged,
  });

  final bool useNthWeekday;
  final TextEditingController byMonthDayCtrl;
  final int bySetPos;
  final RRuleWeekday bySetPosDay;
  final void Function(bool) onToggleMode;
  final void Function(int) onSetPosChanged;
  final void Function(RRuleWeekday) onSetPosDayChanged;
  final void Function(String) onMonthDayChanged;

  @override
  Widget build(BuildContext context) {
    return RadioGroup<bool>(
      groupValue: useNthWeekday,
      onChanged: (v) => onToggleMode(v!),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RadioListTile<bool>(
            contentPadding: EdgeInsets.zero,
            title: Row(
              children: [
                Text(tr('On day ')),
                SizedBox(
                  width: 56,
                  child: TextField(
                    controller: byMonthDayCtrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    enabled: !useNthWeekday,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      isDense: true,
                    ),
                    onChanged: onMonthDayChanged,
                  ),
                ),
              ],
            ),
            value: false,
          ),
          RadioListTile<bool>(
            contentPadding: EdgeInsets.zero,
            title: Row(
              children: [
                Text(tr('On the ')),
                DropdownButton<int>(
                  value: bySetPos,
                  items: [
                    const DropdownMenuItem(value: 1, child: Text('1st')),
                    const DropdownMenuItem(value: 2, child: Text('2nd')),
                    const DropdownMenuItem(value: 3, child: Text('3rd')),
                    const DropdownMenuItem(value: 4, child: Text('4th')),
                    const DropdownMenuItem(value: 5, child: Text('5th')),
                    DropdownMenuItem(value: -1, child: Text(tr('Last'))),
                  ],
                  onChanged: useNthWeekday
                      ? (v) {
                          if (v != null) onSetPosChanged(v);
                        }
                      : null,
                ),
                const SizedBox(width: 8),
                DropdownButton<RRuleWeekday>(
                  value: bySetPosDay,
                  items: RRuleWeekday.values
                      .map((d) => DropdownMenuItem(
                            value: d,
                            child: Text(d.fullLabel),
                          ))
                      .toList(),
                  onChanged: useNthWeekday
                      ? (v) {
                          if (v != null) onSetPosDayChanged(v);
                        }
                      : null,
                ),
              ],
            ),
            value: true,
          ),
        ],
      ),
    );
  }
}

class _YearlyDetail extends StatelessWidget {
  const _YearlyDetail({
    required this.byMonth,
    required this.dayCtrl,
    required this.onMonthChanged,
    required this.onDayChanged,
  });

  final int byMonth;
  final TextEditingController dayCtrl;
  final void Function(int) onMonthChanged;
  final void Function(String) onDayChanged;

  static List<(int, String)> get _months => [
        (1, tr('January')),
        (2, tr('February')),
        (3, tr('March')),
        (4, tr('April')),
        (5, tr('May')),
        (6, tr('June')),
        (7, tr('July')),
        (8, tr('August')),
        (9, tr('September')),
        (10, tr('October')),
        (11, tr('November')),
        (12, tr('December')),
      ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(tr('On ')),
        DropdownButton<int>(
          value: byMonth,
          items: _months
              .map((m) => DropdownMenuItem(value: m.$1, child: Text(m.$2)))
              .toList(),
          onChanged: (v) {
            if (v != null) onMonthChanged(v);
          },
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 56,
          child: TextField(
            controller: dayCtrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              isDense: true,
            ),
            onChanged: onDayChanged,
          ),
        ),
      ],
    );
  }
}

enum _EndCondition { never, until, count }

class _EndConditionPicker extends StatelessWidget {
  const _EndConditionPicker({
    required this.condition,
    required this.until,
    required this.countCtrl,
    required this.onConditionChanged,
    required this.onUntilPicked,
    required this.onCountChanged,
  });

  final _EndCondition condition;
  final DateTime? until;
  final TextEditingController countCtrl;
  final void Function(_EndCondition) onConditionChanged;
  final void Function(DateTime) onUntilPicked;
  final void Function(String) onCountChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('End'), style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        RadioGroup<_EndCondition>(
          groupValue: condition,
          onChanged: (v) {
            if (v != null) onConditionChanged(v);
          },
          child: Column(
            children: [
              RadioListTile<_EndCondition>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(tr('Never')),
                value: _EndCondition.never,
              ),
              RadioListTile<_EndCondition>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Row(
                  children: [
                    Text(tr('On ')),
                    if (condition == _EndCondition.until)
                      TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: until ?? DateTime.now(),
                            firstDate: DateTime.now(),
                            lastDate:
                                DateTime.now().add(const Duration(days: 3650)),
                          );
                          if (picked != null) onUntilPicked(picked);
                        },
                        child: Text(until != null
                            ? '${until!.year}-${until!.month.toString().padLeft(2, '0')}-${until!.day.toString().padLeft(2, '0')}'
                            : tr('Pick date')),
                      ),
                  ],
                ),
                value: _EndCondition.until,
              ),
              RadioListTile<_EndCondition>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Row(
                  children: [
                    Text(tr('After ')),
                    SizedBox(
                      width: 56,
                      child: TextField(
                        controller: countCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        enabled: condition == _EndCondition.count,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          isDense: true,
                        ),
                        onChanged: onCountChanged,
                      ),
                    ),
                    const Text(' times'),
                  ],
                ),
                value: _EndCondition.count,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
