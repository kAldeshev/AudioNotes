import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/calendar/presentation/providers/calendar_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/recurrence/presentation/providers/recurrence_providers.dart';
import '../../../ai_insights/data/services/ai_key_store.dart';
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

/// Whether the "+" button for typing a task is shown on the task list.
final manualInputEnabledProvider = _prefProvider(
  AppConstants.manualInputEnabledKey,
  true,
);

/// Whether the microphone button for dictating a task is shown.
final voiceInputEnabledProvider = _prefProvider(
  AppConstants.voiceInputEnabledKey,
  true,
);

/// Recognition language for dictation: 'auto', 'ru' or 'en'.
final voiceLanguageProvider = _prefProvider(
  AppConstants.voiceLanguageKey,
  'auto',
);

/// How large task cards are drawn in the list.
final cardScaleProvider = _prefProvider(AppConstants.cardScaleKey, 1.0);

/// The day the week strip on the main screen starts with.
final weekStartProvider = _prefProvider(
  AppConstants.weekStartKey,
  DateTime.monday,
);

/// Whether a new subtask goes to the top of the list instead of the end.
final newSubtasksOnTopProvider = _prefProvider(
  AppConstants.subtasksOnTopKey,
  true,
);

/// Whether the button for typing a whole task in one line is shown.
final oneLineInputEnabledProvider = _prefProvider(
  AppConstants.oneLineInputEnabledKey,
  true,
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

StateNotifierProvider<_PrefNotifier<T>, T> _prefProvider<T extends Object>(
  String key,
  T defaultValue,
) =>
    StateNotifierProvider<_PrefNotifier<T>, T>(
      (ref) => _PrefNotifier(
        ref.watch(sharedPreferencesProvider),
        key,
        defaultValue,
      ),
    );

/// A setting kept in SharedPreferences under [_key].
class _PrefNotifier<T extends Object> extends StateNotifier<T> {
  _PrefNotifier(this._prefs, this._key, T defaultValue)
      : super(_prefs.get(_key) as T? ?? defaultValue);

  final SharedPreferences _prefs;
  final String _key;

  Future<void> set(T value) async {
    state = value;
    await switch (value) {
      final bool v => _prefs.setBool(_key, v),
      final int v => _prefs.setInt(_key, v),
      final double v => _prefs.setDouble(_key, v),
      final String v => _prefs.setString(_key, v),
      _ => throw UnsupportedError('Unsupported setting type $T'),
    };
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

/// API keys entered in Settings. main() replaces it with the loaded one.
final aiKeyStoreProvider = Provider<AiKeyStore>(
  (_) => AiKeyStore(const FlutterSecureStorage()),
);

// ── AI service ────────────────────────────────────────────────────────────────

final taskUnderstandingServiceProvider =
    Provider<TaskUnderstandingService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  // Read settings when each task is submitted. The preference object is
  // mutable, but Riverpod does not rebuild this provider when a key changes.
  return _PreferencesTaskUnderstandingService(
    prefs,
    ref.watch(aiKeyStoreProvider),
  );
});

class _PreferencesTaskUnderstandingService implements TaskUnderstandingService {
  const _PreferencesTaskUnderstandingService(this._prefs, this._keys);

  final SharedPreferences _prefs;
  final AiKeyStore _keys;

  @override
  Future<TaskUnderstanding> understand(
    String text,
    DateTime now, {
    TaskVocabulary vocabulary = const TaskVocabulary(),
  }) {
    final providerName =
        _prefs.getString(AppConstants.aiProviderTypeKey) ?? 'openai';
    final keyOverride = _keys[providerName] ?? '';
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
    onSharedRenamed: (project) => ref
        .read(sharedProjectRepositoryProvider)
        .updateProjectMetadata(project),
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
  (ref) => VoiceInputNotifier(language: ref.read(voiceLanguageProvider)),
);
