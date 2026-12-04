import 'package:equatable/equatable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../domain/entities/priority.dart';
import '../../domain/entities/task.dart';

enum TaskSort {
  newestFirst,
  oldestFirst,
  dueDate,
  priority,
  alphabetical,
  completedAt;

  String get label => switch (this) {
        TaskSort.newestFirst => 'Newest first',
        TaskSort.oldestFirst => 'Oldest first',
        TaskSort.dueDate => 'By due date',
        TaskSort.priority => 'By priority',
        TaskSort.alphabetical => 'A – Z',
        TaskSort.completedAt => 'Recently completed',
      };
}

enum DueFilter {
  today,
  tomorrow,
  thisWeek,
  nextWeek,
  other;

  String get label => switch (this) {
        DueFilter.today => 'Today',
        DueFilter.tomorrow => 'Tomorrow',
        DueFilter.thisWeek => 'This week',
        DueFilter.nextWeek => 'Next week',
        DueFilter.other => 'Other',
      };

  /// Whether a task due on [date] belongs here at [now]. Weeks start on
  /// Monday; "Other" is everything outside this week and the next one.
  bool matches(DateTime? date, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    DateTime day(int offset) =>
        DateTime(today.year, today.month, today.day + offset);
    final thisWeek = day(1 - today.weekday);
    final nextWeek = day(8 - today.weekday);
    final afterNextWeek = day(15 - today.weekday);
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
  final TaskPriority? priorityFilter;
  final String? statusFilter;
  final DueFilter? dueFilter;
  final String currentProjectId;
  final Task? pendingTask;
  final String? pendingProjectName;

  const TasksState({
    this.tasks = const [],
    this.isLoading = false,
    this.isAddingTask = false,
    this.errorMessage,
    this.sort = TaskSort.newestFirst,
    this.priorityFilter,
    this.statusFilter,
    this.dueFilter,
    this.currentProjectId = AppConstants.inboxProjectId,
    this.pendingTask,
    this.pendingProjectName,
  });

  static const Object _keep = Object();

  TasksState copyWith({
    List<Task>? tasks,
    bool? isLoading,
    bool? isAddingTask,
    Object? errorMessage = _keep,
    TaskSort? sort,
    Object? priorityFilter = _keep,
    Object? statusFilter = _keep,
    Object? dueFilter = _keep,
    String? currentProjectId,
    Object? pendingTask = _keep,
    Object? pendingProjectName = _keep,
  }) =>
      TasksState(
        tasks: tasks ?? this.tasks,
        isLoading: isLoading ?? this.isLoading,
        isAddingTask: isAddingTask ?? this.isAddingTask,
        errorMessage: identical(errorMessage, _keep)
            ? this.errorMessage
            : errorMessage as String?,
        sort: sort ?? this.sort,
        priorityFilter: identical(priorityFilter, _keep)
            ? this.priorityFilter
            : priorityFilter as TaskPriority?,
        statusFilter: identical(statusFilter, _keep)
            ? this.statusFilter
            : statusFilter as String?,
        dueFilter: identical(dueFilter, _keep)
            ? this.dueFilter
            : dueFilter as DueFilter?,
        currentProjectId: currentProjectId ?? this.currentProjectId,
        pendingTask: identical(pendingTask, _keep)
            ? this.pendingTask
            : pendingTask as Task?,
        pendingProjectName: identical(pendingProjectName, _keep)
            ? this.pendingProjectName
            : pendingProjectName as String?,
      );

  /// Tasks of the current project after filters and sort; [info] holds the
  /// statuses of that project.
  List<Task> visibleTasks(TrackerInfo info) =>
      _applySort(_applyFilters(_tasksInCurrentProject, info));

  /// The status filter, if it belongs to the database of [info].
  String? statusFilterFor(TrackerInfo info) =>
      info.choices.any((s) => s.name == statusFilter) ? statusFilter : null;

  bool hasFilters(TrackerInfo info) =>
      priorityFilter != null ||
      statusFilterFor(info) != null ||
      dueFilter != null;

  List<Task> get _tasksInCurrentProject =>
      tasks.where((t) => t.projectId == currentProjectId).toList();

  List<Task> _applyFilters(List<Task> all, TrackerInfo info) {
    final now = DateTime.now();
    final status = statusFilterFor(info);
    return all
        .where((t) =>
            (priorityFilter == null || t.priority == priorityFilter) &&
            (status == null ||
                info.effectiveStatus(t.status, isCompleted: t.isCompleted) ==
                    status) &&
            (dueFilter == null ||
                dueFilter!.matches(t.dueDate ?? t.reminderAt, now)))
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
      ];
}
