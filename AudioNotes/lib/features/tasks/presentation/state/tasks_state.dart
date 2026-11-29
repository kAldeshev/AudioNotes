import 'package:equatable/equatable.dart';

import '../../../../core/constants/app_constants.dart';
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

enum TaskFilter {
  all,
  completed,
  incomplete,
  highPriority,
  mediumPriority,
  lowPriority,
  today,
  upcoming,
  noDate;

  String get label => switch (this) {
        TaskFilter.all => 'All',
        TaskFilter.completed => 'Done',
        TaskFilter.incomplete => 'Active',
        TaskFilter.highPriority => 'High priority',
        TaskFilter.mediumPriority => 'Medium',
        TaskFilter.lowPriority => 'Low priority',
        TaskFilter.today => 'Today',
        TaskFilter.upcoming => 'Upcoming',
        TaskFilter.noDate => 'No date',
      };
}

class TasksState extends Equatable {
  final List<Task> tasks;
  final bool isLoading;
  final bool isAddingTask;
  final String? errorMessage;
  final TaskSort sort;
  final TaskFilter filter;
  final String currentProjectId;
  final Task? pendingTask;
  final String? pendingProjectName;

  const TasksState({
    this.tasks = const [],
    this.isLoading = false,
    this.isAddingTask = false,
    this.errorMessage,
    this.sort = TaskSort.newestFirst,
    this.filter = TaskFilter.all,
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
    TaskFilter? filter,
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
        filter: filter ?? this.filter,
        currentProjectId: currentProjectId ?? this.currentProjectId,
        pendingTask: identical(pendingTask, _keep)
            ? this.pendingTask
            : pendingTask as Task?,
        pendingProjectName: identical(pendingProjectName, _keep)
            ? this.pendingProjectName
            : pendingProjectName as String?,
      );

  List<Task> get displayedTasks =>
      _applySort(_applyFilter(_tasksInCurrentProject));

  List<Task> get _tasksInCurrentProject =>
      tasks.where((t) => t.projectId == currentProjectId).toList();

  List<Task> _applyFilter(List<Task> all) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    return switch (filter) {
      TaskFilter.all => all,
      TaskFilter.completed => all.where((t) => t.isCompleted).toList(),
      TaskFilter.incomplete => all.where((t) => !t.isCompleted).toList(),
      TaskFilter.highPriority =>
        all.where((t) => t.priority == TaskPriority.high).toList(),
      TaskFilter.mediumPriority =>
        all.where((t) => t.priority == TaskPriority.medium).toList(),
      TaskFilter.lowPriority =>
        all.where((t) => t.priority == TaskPriority.low).toList(),
      TaskFilter.today => all.where((t) {
          if (t.dueDate == null) return false;
          final d = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
          return d == today;
        }).toList(),
      TaskFilter.upcoming => all.where((t) {
          if (t.dueDate == null) return false;
          final d = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
          return !d.isBefore(tomorrow);
        }).toList(),
      TaskFilter.noDate => all.where((t) => t.dueDate == null).toList(),
    };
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
        filter,
        currentProjectId,
        pendingTask,
        pendingProjectName,
      ];
}
