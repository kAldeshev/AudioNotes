import 'package:equatable/equatable.dart';

import '../../domain/entities/task.dart';

class TasksState extends Equatable {
  final List<Task> tasks;
  final bool isLoading;
  final String? errorMessage;

  const TasksState({
    this.tasks = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  TasksState copyWith({
    List<Task>? tasks,
    bool? isLoading,
    String? errorMessage,
  }) {
    return TasksState(
      tasks: tasks ?? this.tasks,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [tasks, isLoading, errorMessage];
}
