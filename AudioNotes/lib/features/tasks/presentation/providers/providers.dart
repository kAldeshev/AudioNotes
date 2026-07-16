import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/task_local_datasource.dart';
import '../../data/repositories/task_repository_impl.dart';
import '../../domain/repositories/task_repository.dart';
import '../../domain/usecases/add_task_usecase.dart';
import '../../domain/usecases/delete_task_usecase.dart';
import '../../domain/usecases/get_tasks_usecase.dart';
import '../../domain/usecases/toggle_task_usecase.dart';
import '../../domain/usecases/update_task_usecase.dart';
import '../notifiers/tasks_notifier.dart';
import '../notifiers/voice_input_notifier.dart';
import '../state/tasks_state.dart';
import '../state/voice_input_state.dart';

// ── Data layer ────────────────────────────────────────────────────────────────

final taskLocalDatasourceProvider = Provider<TaskLocalDatasource>((ref) {
  return TaskLocalDatasourceImpl();
});

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final datasource = ref.watch(taskLocalDatasourceProvider);
  return TaskRepositoryImpl(datasource);
});

// ── Use cases ─────────────────────────────────────────────────────────────────

final getTasksUseCaseProvider = Provider<GetTasksUseCase>((ref) {
  return GetTasksUseCase(ref.watch(taskRepositoryProvider));
});

final addTaskUseCaseProvider = Provider<AddTaskUseCase>((ref) {
  return AddTaskUseCase(ref.watch(taskRepositoryProvider));
});

final toggleTaskUseCaseProvider = Provider<ToggleTaskUseCase>((ref) {
  return ToggleTaskUseCase(ref.watch(taskRepositoryProvider));
});

final deleteTaskUseCaseProvider = Provider<DeleteTaskUseCase>((ref) {
  return DeleteTaskUseCase(ref.watch(taskRepositoryProvider));
});

final updateTaskUseCaseProvider = Provider<UpdateTaskUseCase>((ref) {
  return UpdateTaskUseCase(ref.watch(taskRepositoryProvider));
});

// ── Presentation ──────────────────────────────────────────────────────────────

final tasksProvider = StateNotifierProvider<TasksNotifier, TasksState>((ref) {
  return TasksNotifier(
    getTasks: ref.watch(getTasksUseCaseProvider),
    addTask: ref.watch(addTaskUseCaseProvider),
    toggleTask: ref.watch(toggleTaskUseCaseProvider),
    deleteTask: ref.watch(deleteTaskUseCaseProvider),
    updateTask: ref.watch(updateTaskUseCaseProvider),
  );
});

final voiceInputProvider =
    StateNotifierProvider.autoDispose<VoiceInputNotifier, VoiceInputState>(
  (ref) => VoiceInputNotifier(),
);
