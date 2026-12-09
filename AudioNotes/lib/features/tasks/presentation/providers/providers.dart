import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/calendar/presentation/providers/calendar_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/recurrence/presentation/providers/recurrence_providers.dart';
import '../../../notion_sync/presentation/providers/notion_providers.dart';
import '../../../shared_projects/presentation/providers/shared_repo_provider.dart';
import '../../data/datasources/project_local_datasource.dart';
import '../../data/datasources/task_local_datasource.dart';
import '../../data/repositories/project_repository_impl.dart';
import '../../data/repositories/task_repository_impl.dart';
import '../../data/services/claude_task_understanding_service.dart';
import '../../data/services/fallback_task_understanding_service.dart';
import '../../data/services/openai_task_understanding_service.dart';
import '../../domain/entities/persistent_reminders.dart';
import '../../domain/repositories/project_repository.dart';
import '../../domain/repositories/task_repository.dart';
import '../../domain/services/reminder_service.dart';
import '../../domain/services/task_understanding_service.dart';
import '../../domain/usecases/add_project_usecase.dart';
import '../../domain/usecases/add_task_usecase.dart';
import '../../domain/usecases/delete_project_usecase.dart';
import '../../domain/usecases/delete_task_usecase.dart';
import '../../domain/usecases/get_projects_usecase.dart';
import '../../domain/usecases/get_tasks_usecase.dart';
import '../../domain/usecases/toggle_task_usecase.dart';
import '../../domain/usecases/update_project_usecase.dart';
import '../../domain/usecases/update_task_usecase.dart';
import '../notifiers/persistent_reminders_notifier.dart';
import '../notifiers/projects_notifier.dart';
import '../notifiers/tasks_notifier.dart';
import '../notifiers/voice_input_notifier.dart';
import '../state/projects_state.dart';
import '../state/tasks_state.dart';
import '../state/voice_input_state.dart';

// ── Infrastructure ────────────────────────────────────────────────────────────

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'Override sharedPreferencesProvider in ProviderScope');
});

/// Holds the current Firebase UID; updated by sharedProjectsProvider on auth change.
final currentFirebaseUidProvider = StateProvider<String?>((ref) => null);

/// Which input a home screen widget asked for.
enum WidgetLaunch {
  voice,
  oneLine;

  /// From audionotes://add-task?mode=…; older widgets send no mode.
  static WidgetLaunch fromUri(Uri? uri) =>
      uri?.queryParameters['mode'] == 'line' ? oneLine : voice;
}

/// Set when the app is launched or resumed from a home screen widget tap.
/// TasksScreen reads and resets it to open the input the widget asked for.
final widgetLaunchProvider = StateProvider<WidgetLaunch?>((ref) => null);

/// Whether the home screen widget data sync is enabled (persisted in SharedPreferences).
final widgetSyncEnabledProvider =
    StateNotifierProvider<_BoolPrefNotifier, bool>(
  (ref) {
    final prefs = ref.watch(sharedPreferencesProvider);
    return _BoolPrefNotifier(
      prefs,
      AppConstants.widgetSyncEnabledKey,
      defaultValue: true,
    );
  },
);

/// Whether the "+" button for typing a task is shown on the task list.
final manualInputEnabledProvider =
    StateNotifierProvider<_BoolPrefNotifier, bool>(
  (ref) => _BoolPrefNotifier(
    ref.watch(sharedPreferencesProvider),
    AppConstants.manualInputEnabledKey,
    defaultValue: true,
  ),
);

/// Whether the microphone button for dictating a task is shown.
final voiceInputEnabledProvider =
    StateNotifierProvider<_BoolPrefNotifier, bool>(
  (ref) => _BoolPrefNotifier(
    ref.watch(sharedPreferencesProvider),
    AppConstants.voiceInputEnabledKey,
    defaultValue: true,
  ),
);

/// Recognition language for dictation: 'auto', 'ru' or 'en'.
final voiceLanguageProvider =
    StateNotifierProvider<VoiceLanguageNotifier, String>(
  (ref) => VoiceLanguageNotifier(ref.watch(sharedPreferencesProvider)),
);

class VoiceLanguageNotifier extends StateNotifier<String> {
  VoiceLanguageNotifier(this._prefs)
      : super(_prefs.getString(AppConstants.voiceLanguageKey) ?? 'auto');

  final SharedPreferences _prefs;

  Future<void> set(String value) async {
    state = value;
    await _prefs.setString(AppConstants.voiceLanguageKey, value);
  }
}

/// How large task cards are drawn in the list.
final cardScaleProvider = StateNotifierProvider<CardScaleNotifier, double>(
  (ref) => CardScaleNotifier(ref.watch(sharedPreferencesProvider)),
);

class CardScaleNotifier extends StateNotifier<double> {
  CardScaleNotifier(this._prefs)
      : super(_prefs.getDouble(AppConstants.cardScaleKey) ?? 1.0);

  final SharedPreferences _prefs;

  Future<void> set(double value) async {
    state = value;
    await _prefs.setDouble(AppConstants.cardScaleKey, value);
  }
}

/// The day the week strip on the main screen starts with.
final weekStartProvider = StateNotifierProvider<WeekStartNotifier, int>(
  (ref) => WeekStartNotifier(ref.watch(sharedPreferencesProvider)),
);

class WeekStartNotifier extends StateNotifier<int> {
  WeekStartNotifier(this._prefs)
      : super(_prefs.getInt(AppConstants.weekStartKey) ?? DateTime.monday);

  final SharedPreferences _prefs;

  Future<void> set(int value) async {
    state = value;
    await _prefs.setInt(AppConstants.weekStartKey, value);
  }
}

/// Whether the button for typing a whole task in one line is shown.
final oneLineInputEnabledProvider =
    StateNotifierProvider<_BoolPrefNotifier, bool>(
  (ref) => _BoolPrefNotifier(
    ref.watch(sharedPreferencesProvider),
    AppConstants.oneLineInputEnabledKey,
    defaultValue: true,
  ),
);

/// How reminders of high-priority tasks repeat until the task is done.
final persistentRemindersProvider =
    StateNotifierProvider<PersistentRemindersNotifier, PersistentReminders>(
  (ref) => PersistentRemindersNotifier(
    ref.watch(sharedPreferencesProvider),
    onChanged: (old) =>
        ref.read(tasksProvider.notifier).rescheduleFollowUps(old),
  ),
);

class _BoolPrefNotifier extends StateNotifier<bool> {
  _BoolPrefNotifier(this._prefs, this._key, {required bool defaultValue})
      : super(_prefs.getBool(_key) ?? defaultValue);

  final SharedPreferences _prefs;
  final String _key;

  Future<void> setValue(bool v) async {
    await _prefs.setBool(_key, v);
    state = v;
  }
}

final reminderServiceProvider = Provider<ReminderService>((ref) {
  throw UnimplementedError('Override reminderServiceProvider in ProviderScope');
});

// ── Data layer — tasks ────────────────────────────────────────────────────────

final taskLocalDatasourceProvider = Provider<TaskLocalDatasource>((ref) {
  return TaskLocalDatasourceImpl();
});

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final datasource = ref.watch(taskLocalDatasourceProvider);
  return TaskRepositoryImpl(datasource);
});

// ── Data layer — projects ─────────────────────────────────────────────────────

final projectLocalDatasourceProvider = Provider<ProjectLocalDatasource>((ref) {
  return ProjectLocalDatasourceImpl();
});

final projectRepositoryProvider = Provider<ProjectRepository>((ref) {
  final datasource = ref.watch(projectLocalDatasourceProvider);
  return ProjectRepositoryImpl(datasource);
});

// ── Use cases — tasks ─────────────────────────────────────────────────────────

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

// ── Use cases — projects ──────────────────────────────────────────────────────

final getProjectsUseCaseProvider = Provider<GetProjectsUseCase>((ref) {
  return GetProjectsUseCase(ref.watch(projectRepositoryProvider));
});

final addProjectUseCaseProvider = Provider<AddProjectUseCase>((ref) {
  return AddProjectUseCase(ref.watch(projectRepositoryProvider));
});

final updateProjectUseCaseProvider = Provider<UpdateProjectUseCase>((ref) {
  return UpdateProjectUseCase(ref.watch(projectRepositoryProvider));
});

final deleteProjectUseCaseProvider = Provider<DeleteProjectUseCase>((ref) {
  return DeleteProjectUseCase(ref.watch(projectRepositoryProvider));
});

// ── AI service ────────────────────────────────────────────────────────────────

final taskUnderstandingServiceProvider =
    Provider<TaskUnderstandingService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  // Read settings when each task is submitted. The preference object is
  // mutable, but Riverpod does not rebuild this provider when a key changes.
  return _PreferencesTaskUnderstandingService(prefs);
});

class _PreferencesTaskUnderstandingService implements TaskUnderstandingService {
  const _PreferencesTaskUnderstandingService(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<TaskUnderstanding> understand(
    String text,
    DateTime now, {
    TaskVocabulary vocabulary = const TaskVocabulary(),
  }) {
    final keyOverride =
        _prefs.getString(AppConstants.aiApiKeyOverrideKey) ?? '';
    final providerName =
        _prefs.getString(AppConstants.aiProviderTypeKey) ?? 'openai';
    final isAnthropic = providerName == 'anthropic';

    // NVIDIA works only with the user's own free key.
    if (providerName == 'nvidia' && keyOverride.isNotEmpty) {
      return OpenAITaskUnderstandingService(
        apiKey: keyOverride,
        baseUrl: AppConstants.nvidiaBaseUrl,
        model: _prefs.getString(AppConstants.aiModelKey) ??
            AppConstants.nvidiaDefaultModel,
        name: 'NVIDIA',
        jsonMode: false,
      ).understand(text, now, vocabulary: vocabulary);
    }

    // Runtime key from Settings wins over compile-time --dart-define key.
    final openAiKey = (!isAnthropic && keyOverride.isNotEmpty)
        ? keyOverride
        : AppConstants.openAiApiKey;
    final anthropicKey = (isAnthropic && keyOverride.isNotEmpty)
        ? keyOverride
        : AppConstants.anthropicApiKey;

    final TaskUnderstandingService service;
    if (isAnthropic && anthropicKey.isNotEmpty) {
      service = ClaudeTaskUnderstandingService(apiKey: anthropicKey);
    } else if (openAiKey.isNotEmpty) {
      service = OpenAITaskUnderstandingService(apiKey: openAiKey);
    } else if (anthropicKey.isNotEmpty) {
      service = ClaudeTaskUnderstandingService(apiKey: anthropicKey);
    } else {
      service = const FallbackTaskUnderstandingService();
    }
    return service.understand(text, now, vocabulary: vocabulary);
  }
}

// ── Presentation ──────────────────────────────────────────────────────────────

final projectsProvider =
    StateNotifierProvider<ProjectsNotifier, ProjectsState>((ref) {
  return ProjectsNotifier(
    getProjects: ref.watch(getProjectsUseCaseProvider),
    addProject: ref.watch(addProjectUseCaseProvider),
    updateProject: ref.watch(updateProjectUseCaseProvider),
    deleteProject: ref.watch(deleteProjectUseCaseProvider),
  );
});

final tasksProvider = StateNotifierProvider<TasksNotifier, TasksState>((ref) {
  final sharedRepo = ref.read(sharedProjectRepositoryProvider);
  return TasksNotifier(
    getTasks: ref.watch(getTasksUseCaseProvider),
    addTask: ref.watch(addTaskUseCaseProvider),
    deleteTask: ref.watch(deleteTaskUseCaseProvider),
    updateTask: ref.watch(updateTaskUseCaseProvider),
    understandingService: ref.watch(taskUnderstandingServiceProvider),
    reminderService: ref.watch(reminderServiceProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    projectRepository: ref.watch(projectRepositoryProvider),
    calendarSync: ref.watch(calendarSyncServiceProvider),
    rruleGenerator: ref.watch(rruleGeneratorProvider),
    occurrenceGenerator: ref.watch(occurrenceGeneratorProvider),
    sharedRepo: sharedRepo,
    getFirebaseUid: () => ref.read(currentFirebaseUidProvider),
    getSharedProjectIds: () => ref
        .read(projectsProvider)
        .projects
        .where((p) => p.isShared)
        .map((p) => p.id)
        .toSet(),
    onTaskDeleted: (id) =>
        ref.read(notionSyncServiceProvider).markTaskDeleted(id),
    planner: ref.watch(recurringTaskPlannerProvider),
    relinkTask: (id, newId) =>
        ref.read(notionSyncServiceProvider).relinkTask(id, newId),
    trackerInfo: (id) => ref.read(trackerInfoProvider(id)),
    exclusive: (action) =>
        ref.read(notionSyncServiceProvider).exclusive(action),
  );
});

final voiceInputProvider =
    StateNotifierProvider.autoDispose<VoiceInputNotifier, VoiceInputState>(
  (ref) => VoiceInputNotifier(),
);
