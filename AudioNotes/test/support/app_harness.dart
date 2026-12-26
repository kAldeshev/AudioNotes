import 'package:audio_notes/core/calendar/presentation/providers/calendar_providers.dart';
import 'package:audio_notes/core/theme/app_theme.dart';
import 'package:audio_notes/features/notion_sync/domain/entities/tracker_info.dart';
import 'package:audio_notes/features/notion_sync/presentation/providers/notion_providers.dart';
import 'package:audio_notes/features/shared_projects/domain/repositories/shared_project_repository.dart';
import 'package:audio_notes/features/shared_projects/presentation/providers/shared_repo_provider.dart';
import 'package:audio_notes/features/tasks/data/datasources/task_local_datasource.dart';
import 'package:audio_notes/features/tasks/data/models/task_model.dart';
import 'package:audio_notes/features/tasks/domain/entities/project.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:audio_notes/features/tasks/domain/repositories/project_repository.dart';
import 'package:audio_notes/features/tasks/domain/services/reminder_service.dart';
import 'package:audio_notes/features/tasks/presentation/providers/providers.dart';
import 'package:audio_notes/features/tasks/presentation/widgets/update_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeTasks implements TaskLocalDatasource {
  final rows = <String, TaskModel>{};
  @override
  Future<List<TaskModel>> getAllTasks() async => rows.values.toList();
  @override
  Future<void> insertTask(TaskModel task) async => rows[task.id] = task;
  @override
  Future<void> updateTask(TaskModel task) async => rows[task.id] = task;
  @override
  Future<void> upsertTask(TaskModel task) async => rows[task.id] = task;
  @override
  Future<void> deleteTask(String id) async => rows.remove(id);
}

class _Projects implements ProjectRepository {
  _Projects(this.rows);
  final List<Project> rows;
  @override
  Future<List<Project>> getProjects() async => rows;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Reminders implements ReminderService {
  @override
  Stream<void> get doneTapped => const Stream.empty();
  @override
  List<String> takeDone() => const [];
  @override
  Future<void> cancel(String taskId) async {}
  @override
  Future<void> cancelFollowUps(String taskId) async {}
  @override
  Future<void> schedule(String taskId, String title, DateTime at) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Remote implements SharedProjectRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [home] in the app's theme over in-memory data, offline and with the tour
/// already finished.
Future<Widget> appHarness(
  Widget home, {
  FakeTasks? store,
  List<Task> tasks = const [],
  List<Project> projects = const [],
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('en'),
}) async {
  SharedPreferences.setMockInitialValues({
    'offline_mode': true,
    'onboarding_completed': true,
    'tutorial_stage': 3,
    'tutorial_settings_done': true,
  });
  PackageInfo.setMockInitialValues(
    appName: 'AudioNotes',
    packageName: 'test',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );
  final prefs = await SharedPreferences.getInstance();
  final data = store ?? FakeTasks();
  for (final t in tasks) {
    data.rows[t.id] = TaskModel.fromEntity(t);
  }
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      reminderServiceProvider.overrideWithValue(_Reminders()),
      taskLocalDatasourceProvider.overrideWithValue(data),
      projectRepositoryProvider.overrideWithValue(_Projects(projects)),
      sharedProjectRepositoryProvider.overrideWithValue(_Remote()),
      // The real one reads the tasks back, which Riverpod rejects in debug
      // mode as a circular dependency.
      trackerInfoProvider.overrideWith((ref, id) => TrackerInfo.local),
      connectivityProvider.overrideWith((ref) => Stream.value(false)),
      availableUpdateProvider.overrideWith(
        (ref) => AvailableUpdateNotifier(prefs, () async => null),
      ),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}
