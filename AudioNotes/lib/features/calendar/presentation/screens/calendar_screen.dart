import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/recurrence/presentation/providers/recurrence_providers.dart';
import '../../../../features/tasks/domain/entities/task.dart';
import '../../../../features/tasks/presentation/providers/providers.dart';
import '../widgets/calendar_task_list.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedDay = now;
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  Map<DateTime, List<Task>> _buildEventMap(List<Task> tasks) {
    final map = <DateTime, List<Task>>{};
    final occGen = ref.read(occurrenceGeneratorProvider);

    // Window: ±2 months around focused day
    final windowStart = DateTime(_focusedDay.year, _focusedDay.month - 2);
    final windowEnd = DateTime(_focusedDay.year, _focusedDay.month + 3, 0);
    final window = DateTimeRange(start: windowStart, end: windowEnd);

    for (final task in tasks) {
      if (task.isOccurrence && task.occurrenceDate != null) {
        // Stored exception occurrence — key by its explicit occurrence date
        final key = _dateKey(task.occurrenceDate!);
        map.putIfAbsent(key, () => []).add(task);
        continue;
      }

      if (task.isRecurring) {
        final occurrences = occGen.generate(task, window);
        for (final occ in occurrences) {
          map.putIfAbsent(_dateKey(occ), () => []).add(task);
        }
        continue;
      }

      if (task.reminderAt != null) {
        map.putIfAbsent(_dateKey(task.reminderAt!), () => []).add(task);
      }
    }

    return map;
  }

  DateTime _dateKey(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allTasks = ref.watch(tasksProvider).tasks;
    final eventMap = _buildEventMap(allTasks);

    final selectedDayKey =
        _selectedDay != null ? _dateKey(_selectedDay!) : null;
    final selectedTasks =
        (selectedDayKey != null ? eventMap[selectedDayKey] : null) ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Calendar')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: TableCalendar<Task>(
                  // Leaves room for the list above the tab bar.
                  rowHeight: 44,
                  firstDay: DateTime.utc(2020),
                  lastDay: DateTime.utc(2030, 12, 31),
                  focusedDay: _focusedDay,
                  startingDayOfWeek:
                      ref.watch(weekStartProvider) == DateTime.sunday
                          ? StartingDayOfWeek.sunday
                          : StartingDayOfWeek.monday,
                  selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                  availableCalendarFormats: {CalendarFormat.month: tr('Month')},
                  eventLoader: (day) {
                    final key = _dateKey(day);
                    return eventMap[key] ?? [];
                  },
                  onDaySelected: (selectedDay, focusedDay) {
                    setState(() {
                      _selectedDay = selectedDay;
                      _focusedDay = focusedDay;
                    });
                  },
                  onPageChanged: (focusedDay) {
                    setState(() => _focusedDay = focusedDay);
                  },
                  calendarStyle: CalendarStyle(
                    todayDecoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    todayTextStyle: TextStyle(
                      color: theme.colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                    selectedDecoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    selectedTextStyle: TextStyle(
                      color: theme.colorScheme.onPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    markerDecoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    markerSize: 5,
                    markersMaxCount: 3,
                    markerMargin: const EdgeInsets.symmetric(horizontal: 1),
                    defaultTextStyle: const TextStyle(fontSize: 15),
                    weekendTextStyle:
                        TextStyle(fontSize: 15, color: theme.colorScheme.error),
                    outsideTextStyle: TextStyle(
                        fontSize: 15,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.3)),
                  ),
                  headerStyle: HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                    titleTextStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    leftChevronIcon: Icon(Icons.chevron_left_rounded,
                        color: theme.colorScheme.onSurface),
                    rightChevronIcon: Icon(Icons.chevron_right_rounded,
                        color: theme.colorScheme.onSurface),
                  ),
                  daysOfWeekStyle: DaysOfWeekStyle(
                    weekdayStyle: TextStyle(
                        fontSize: 12,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                    weekendStyle: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.error.withValues(alpha: 0.7)),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: CalendarTaskList(
              tasks: selectedTasks,
              day: _selectedDay,
            ),
          ),
        ],
      ),
    );
  }
}
