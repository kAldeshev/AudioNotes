import 'dart:async';

import 'package:audio_notes/core/auth/domain/entities/app_user.dart';
import 'package:audio_notes/features/shared_projects/domain/entities/project_invitation.dart';
import 'package:audio_notes/features/shared_projects/domain/entities/shared_task_changes.dart';
import 'package:audio_notes/features/shared_projects/domain/repositories/shared_project_repository.dart';
import 'package:audio_notes/features/shared_projects/presentation/notifiers/shared_projects_notifier.dart';
import 'package:audio_notes/features/shared_projects/presentation/providers/shared_repo_provider.dart';
import 'package:audio_notes/features/tasks/data/datasources/task_local_datasource.dart';
import 'package:audio_notes/features/tasks/data/models/task_model.dart';
import 'package:audio_notes/features/tasks/domain/entities/project.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:audio_notes/features/tasks/domain/repositories/project_repository.dart';
import 'package:audio_notes/features/tasks/domain/services/reminder_service.dart';
import 'package:audio_notes/features/tasks/presentation/providers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Tasks implements TaskLocalDatasource {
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
  final rows = <String, Project>{};
  @override
  Future<List<Project>> getProjects() async => rows.values.toList();
  @override
  Future<void> addProject(Project project) async => rows[project.id] = project;
  @override
  Future<void> updateProject(Project project) async =>
      rows[project.id] = project;
  @override
  Future<void> deleteProject(String id) async => rows.remove(id);
}

class _Reminders implements ReminderService {
  final log = <String>[];
  @override
  Stream<void> get doneTapped => const Stream.empty();
  @override
  List<String> takeDone() => const [];
  @override
  Future<void> cancel(String taskId) async => log.add('cancel $taskId');
  @override
  Future<void> cancelFollowUps(String taskId) async {}
  @override
  Future<void> schedule(String taskId, String title, DateTime at) async =>
      log.add('schedule $taskId');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Remote implements SharedProjectRepository {
  final log = <String>[];
  final tasks = StreamController<SharedTaskChanges>.broadcast();
  final project = StreamController<Project?>.broadcast();
  @override
  Future<void> registerUser(AppUser user, String uid) async {}
  @override
  Stream<List<ProjectInvitation>> watchInvitations(String email) =>
      const Stream.empty();
  @override
  Stream<SharedTaskChanges> watchTasks(String id) => tasks.stream;
  @override
  Stream<Project?> watchProject(String id) => project.stream;
  @override
  Future<bool> isRegistered(String email) async => true;
  @override
  Future<void> publishProject(Project p, AppUser owner, String uid) async =>
      log.add('publish');
  @override
  Future<void> uploadTasks(List<Task> tasks, String id, String uid) async =>
      log.add('upload ${tasks.map((t) => t.id).join(',')}');
  @override
  Future<void> sendInvitation(ProjectInvitation invitation) async =>
      log.add('invite');
  @override
  Future<void> stopSharing(String id, String uid) async =>
      tasks.add(const SharedTaskChanges(removed: ['s1']));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Tasks tasks;
  late _Projects projects;
  late _Reminders reminders;
  late _Remote remote;
  late ProviderContainer container;
  late SharedProjectsNotifier shared;

  Task task(String id, String projectId, {String? title, DateTime? remind}) =>
      Task(
        id: id,
        title: title ?? id,
        isCompleted: false,
        createdAt: DateTime(2026),
        projectId: projectId,
        reminderAt: remind,
      );

  Project project(String id, {bool isShared = false}) => Project(
        id: id,
        name: id,
        createdAt: DateTime(2026),
        color: 0,
        isShared: isShared,
        ownerId: isShared ? 'me' : null,
      );

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  Future<void> start() async {
    container.read(tasksProvider);
    await shared.init(
      AppUser(
        id: 'g',
        displayName: 'Me',
        email: 'me@x.kz',
        provider: 'google',
        createdAt: DateTime(2026),
      ),
      'me',
    );
    await settle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tasks = _Tasks();
    projects = _Projects();
    reminders = _Reminders();
    remote = _Remote();
    final notifier = Provider((ref) => SharedProjectsNotifier(
          repo: remote,
          localDatasource: tasks,
          projectRepo: projects,
          ref: ref,
        ));
    container = ProviderContainer(overrides: [
      sharedPreferencesProvider
          .overrideWithValue(await SharedPreferences.getInstance()),
      reminderServiceProvider.overrideWithValue(reminders),
      taskLocalDatasourceProvider.overrideWithValue(tasks),
      projectRepositoryProvider.overrideWithValue(projects),
      sharedProjectRepositoryProvider.overrideWithValue(remote),
    ]);
    addTearDown(container.dispose);
    shared = container.read(notifier);
  });

  test('a done task does not ring, a reopened one does', () async {
    final t = task('t', 'inbox',
        remind: DateTime.now().add(const Duration(days: 1)));
    tasks.rows['t'] = TaskModel.fromEntity(t);
    final notifier = container.read(tasksProvider.notifier);
    await settle();
    reminders.log.clear();

    await notifier.toggleTask(t);
    await settle();
    expect(reminders.log, ['cancel t']);

    await notifier.toggleTask(container.read(tasksProvider).tasks.single);
    await settle();
    expect(reminders.log.last, 'schedule t');
  });

  test('members change shared tasks but not private ones', () async {
    projects.rows.addAll({
      's': project('s', isShared: true),
      'private': project('private'),
    });
    for (final t in [task('s1', 's'), task('s2', 's'), task('p1', 'private')]) {
      tasks.rows[t.id] = TaskModel.fromEntity(t);
    }
    await start();
    remote.tasks.add(SharedTaskChanges(
      saved: [task('s2', 's', title: 'new'), task('p1', 's', title: 'stolen')],
      removed: const ['s1', 'p1'],
    ));
    await settle();
    expect(tasks.rows.keys, ['s2', 'p1']);
    expect(tasks.rows['s2']!.title, 'new');
    expect(tasks.rows['p1']!.title, 'p1');
  });

  test('sharing uploads existing tasks before the invitation', () async {
    projects.rows['s'] = project('s');
    tasks.rows['s1'] = TaskModel.fromEntity(task('s1', 's'));
    tasks.rows['x'] = TaskModel.fromEntity(task('x', 'inbox'));
    await start();
    await shared.shareProject(projects.rows['s']!, 'bob@x.kz');
    expect(remote.log, ['publish', 'upload s1', 'invite']);
    expect(projects.rows['s']!.isShared, isTrue);
  });

  test('tasks stay on the device when sharing stops', () async {
    projects.rows['s'] = project('s', isShared: true);
    tasks.rows['s1'] = TaskModel.fromEntity(task('s1', 's'));
    await start();
    await shared.stopSharing(projects.rows['s']!);
    await settle();
    expect(tasks.rows.keys, ['s1']);
    expect(projects.rows['s']!.isShared, isFalse);
  });

  test('a removed member keeps a private copy', () async {
    projects.rows['s'] = project('s', isShared: true);
    tasks.rows['s1'] = TaskModel.fromEntity(task('s1', 's'));
    await start();
    remote.project.add(null);
    await settle();
    expect(projects.rows['s']!.isShared, isFalse);
    expect(tasks.rows.keys, ['s1']);
  });
}
