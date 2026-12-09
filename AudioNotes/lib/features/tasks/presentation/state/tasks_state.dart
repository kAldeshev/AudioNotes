import 'package:equatable/equatable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/task.dart';

enum TaskSort {
  newestFirst,
  oldestFirst,
  dueDate,
  priority,
  alphabetical,
  completedAt,
  manual;

  String get label => switch (this) {
        TaskSort.newestFirst => tr('Newest first'),
        TaskSort.oldestFirst => tr('Oldest first'),
        TaskSort.dueDate => tr('By due date'),
        TaskSort.priority => tr('By priority'),
        TaskSort.alphabetical => tr('A – Z'),
        TaskSort.completedAt => tr('Recently completed'),
        TaskSort.manual => tr('Manual (drag to reorder)'),
      };
}

/// [order] with the ids of [moved] put back into the places they held, in
/// their new order. Hidden tasks keep their places.
List<String> placeInOrder(List<String> order, List<String> moved) {
  final movedSet = moved.toSet();
  final next = moved.iterator;
  return [
    for (final id in order)
      if (movedSet.contains(id) && next.moveNext()) next.current else id,
  ];
}

enum DueFilter {
  today,
  tomorrow,
  thisWeek,
  nextWeek,
  other;

  String get label => switch (this) {
        DueFilter.today => tr('Today'),
        DueFilter.tomorrow => tr('Tomorrow'),
        DueFilter.thisWeek => tr('This week'),
        DueFilter.nextWeek => tr('Next week'),
        DueFilter.other => tr('Other'),
      };

  /// Whether a task due on [date] belongs here at [now]. Weeks start on
  /// [firstWeekday] (as in Settings); "Other" is everything outside this
  /// week and the next one.
  bool matches(
    DateTime? date,
    DateTime now, {
    int firstWeekday = DateTime.monday,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    DateTime day(int offset) =>
        DateTime(today.year, today.month, today.day + offset);
    final back = (today.weekday - firstWeekday) % 7;
    final thisWeek = day(-back);
    final nextWeek = day(7 - back);
    final afterNextWeek = day(14 - back);
    final d = date == null ? null : DateTime(date.year, date.month, date.day);
    bool within(DateTime from, DateTime to) =>
        d != null && !d.isBefore(from) && d.isBefore(to);
    return switch (this) {
      DueFilter.today => d == today,
      DueFilter.tomorrow => d == day(1),
      DueFilter.thisWeek => within(thisWeek, nextWeek),
      DueFilter.nextWeek => within(nextWeek, afterNextWeek),
      DueFilter.other => !within(thisWeek, afterNextWeek),
    };
  }
}

class TasksState extends Equatable {
  final List<Task> tasks;
  final bool isLoading;
  final bool isAddingTask;
  final String? errorMessage;
  final TaskSort sort;

  /// Selected filter values; an empty set means "any".
  final Set<TaskPriority> priorityFilter;
  final Set<String> statusFilter;
  final Set<DueFilter> dueFilter;
  final String currentProjectId;
  final Task? pendingTask;
  final String? pendingProjectName;

  /// Project id → task ids in the order the user dragged them into.
  final Map<String, List<String>> manualOrder;

  const TasksState({
    this.tasks = const [],
    this.isLoading = false,
    this.isAddingTask = false,
    this.errorMessage,
    this.sort = TaskSort.newestFirst,
    this.priorityFilter = const {},
    this.statusFilter = const {},
    this.dueFilter = const {},
    this.currentProjectId = AppConstants.inboxProjectId,
    this.pendingTask,
    this.pendingProjectName,
    this.manualOrder = const {},
  });

  static const Object _keep = Object();

  TasksState copyWith({
    List<Task>? tasks,
    bool? isLoading,
    bool? isAddingTask,
    Object? errorMessage = _keep,
    TaskSort? sort,
    Set<TaskPriority>? priorityFilter,
    Set<String>? statusFilter,
    Set<DueFilter>? dueFilter,
    String? currentProjectId,
    Object? pendingTask = _keep,
    Object? pendingProjectName = _keep,
    Map<String, List<String>>? manualOrder,
  }) =>
      TasksState(
        tasks: tasks ?? this.tasks,
        isLoading: isLoading ?? this.isLoading,
        isAddingTask: isAddingTask ?? this.isAddingTask,
        errorMessage: identical(errorMessage, _keep)
            ? this.errorMessage
            : errorMessage as String?,
        sort: sort ?? this.sort,
        priorityFilter: priorityFilter ?? this.priorityFilter,
        statusFilter: statusFilter ?? this.statusFilter,
        dueFilter: dueFilter ?? this.dueFilter,
        currentProjectId: currentProjectId ?? this.currentProjectId,
        pendingTask: identical(pendingTask, _keep)
            ? this.pendingTask
            : pendingTask as Task?,
        pendingProjectName: identical(pendingProjectName, _keep)
            ? this.pendingProjectName
            : pendingProjectName as String?,
        manualOrder: manualOrder ?? this.manualOrder,
      );

  /// Tasks of the current project after filters and sort; [info] holds the
  /// statuses of that project, [firstWeekday] the first day of a week.
  List<Task> visibleTasks(
    TrackerInfo info, {
    int firstWeekday = DateTime.monday,
  }) =>
      _applySort(_applyFilters(tasksInCurrentProject, info, firstWeekday));

  /// The selected statuses that belong to the database of [info].
  Set<String> statusFilterFor(TrackerInfo info) => {
        for (final s in info.choices)
          if (statusFilter.contains(s.name)) s.name,
      };

  bool hasFilters(TrackerInfo info) =>
      priorityFilter.isNotEmpty ||
      statusFilterFor(info).isNotEmpty ||
      dueFilter.isNotEmpty;

  /// Ids of every task of the current project in manual order.
  List<String> get manualOrderOfProject => copyWith(sort: TaskSort.manual)
      ._applySort(tasksInCurrentProject)
      .map((t) => t.id)
      .toList();

  List<Task> get tasksInCurrentProject =>
      tasks.where((t) => t.projectId == currentProjectId).toList();

  List<Task> _applyFilters(
    List<Task> all,
    TrackerInfo info,
    int firstWeekday,
  ) {
    final now = DateTime.now();
    final status = statusFilterFor(info);
    return all
        .where((t) =>
            (priorityFilter.isEmpty || priorityFilter.contains(t.priority)) &&
            (status.isEmpty ||
                status.contains(info.effectiveStatus(t.status,
                    isCompleted: t.isCompleted))) &&
            (dueFilter.isEmpty ||
                dueFilter.any((f) => f.matches(
                      t.dueDate ?? t.reminderAt,
                      now,
                      firstWeekday: firstWeekday,
                    ))))
        .toList();
  }

  List<Task> _applySort(List<Task> input) {
    final result = List<Task>.from(input);
    switch (sort) {
      case TaskSort.newestFirst:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case TaskSort.oldestFirst:
        result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      case TaskSort.dueDate:
        result.sort((a, b) {
          if (a.dueDate == null && b.dueDate == null) return 0;
          if (a.dueDate == null) return 1;
          if (b.dueDate == null) return -1;
          return a.dueDate!.compareTo(b.dueDate!);
        });
      case TaskSort.priority:
        result.sort((a, b) => b.priority.index.compareTo(a.priority.index));
      case TaskSort.alphabetical:
        result.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      case TaskSort.completedAt:
        result.sort((a, b) {
          if (a.isCompleted != b.isCompleted) {
            return a.isCompleted ? 1 : -1;
          }
          if (!a.isCompleted) return b.createdAt.compareTo(a.createdAt);
          final aCompletedAt = a.completedAt ?? a.lastModified;
          final bCompletedAt = b.completedAt ?? b.lastModified;
          return bCompletedAt.compareTo(aCompletedAt);
        });
      case TaskSort.manual:
        final order = manualOrder[currentProjectId] ?? const <String>[];
        final rank = {for (var i = 0; i < order.length; i++) order[i]: i};
        result.sort((a, b) {
          final ra = rank[a.id];
          final rb = rank[b.id];
          // Tasks added since the last drag go on top, newest first.
          if (ra == null && rb == null) {
            return b.createdAt.compareTo(a.createdAt);
          }
          if (ra == null) return -1;
          if (rb == null) return 1;
          return ra.compareTo(rb);
        });
    }
    return result;
  }

  @override
  List<Object?> get props => [
        tasks,
        isLoading,
        isAddingTask,
        errorMessage,
        sort,
        priorityFilter,
        statusFilter,
        dueFilter,
        currentProjectId,
        pendingTask,
        pendingProjectName,
        manualOrder,
      ];
}
