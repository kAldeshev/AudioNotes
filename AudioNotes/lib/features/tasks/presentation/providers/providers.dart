import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../data/datasources/task_local_datasource.dart';
import '../../data/repositories/task_repository_impl.dart';
import '../../data/services/claude_task_understanding_service.dart';
import '../../data/services/fallback_task_understanding_service.dart';
import '../../data/services/openai_task_understanding_service.dart';
import '../../domain/repositories/task_repository.dart';
import '../../domain/services/reminder_service.dart';
import '../../domain/services/task_understanding_service.dart';
import '../../domain/usecases/add_task_usecase.dart';
import '../../domain/usecases/delete_task_usecase.dart';
import '../../domain/usecases/get_tasks_usecase.dart';
import '../../domain/usecases/toggle_task_usecase.dart';
import '../../domain/usecases/update_task_usecase.dart';
import '../notifiers/tasks_notifier.dart';
import '../notifiers/voice_input_notifier.dart';
import '../state/tasks_state.dart';
import '../state/voice_input_state.dart';

// ── Infrastructure ────────────────────────────────────────────────────────────

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Override sharedPreferencesProvider in ProviderScope');
});

final reminderServiceProvider = Provider<ReminderService>((ref) {
  throw UnimplementedError('Override reminderServiceProvider in ProviderScope');
});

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

// ── AI service ────────────────────────────────────────────────────────────────

final taskUnderstandingServiceProvider = Provider<TaskUnderstandingService>((ref) {
  if (AppConstants.openAiApiKey.isNotEmpty) {
    return const OpenAITaskUnderstandingService();
  }
  if (AppConstants.anthropicApiKey.isNotEmpty) {
    return const ClaudeTaskUnderstandingService();
  }
  return const FallbackTaskUnderstandingService();
});

// ── Presentation ──────────────────────────────────────────────────────────────

final tasksProvider = StateNotifierProvider<TasksNotifier, TasksState>((ref) {
  return TasksNotifier(
    getTasks: ref.watch(getTasksUseCaseProvider),
    addTask: ref.watch(addTaskUseCaseProvider),
    toggleTask: ref.watch(toggleTaskUseCaseProvider),
    deleteTask: ref.watch(deleteTaskUseCaseProvider),
    updateTask: ref.watch(updateTaskUseCaseProvider),
    understandingService: ref.watch(taskUnderstandingServiceProvider),
    reminderService: ref.watch(reminderServiceProvider),
    prefs: ref.watch(sharedPreferencesProvider),
  );
});

final voiceInputProvider =
    StateNotifierProvider.autoDispose<VoiceInputNotifier, VoiceInputState>(
  (ref) => VoiceInputNotifier(),
);
