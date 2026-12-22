import 'dart:convert';
import 'dart:io';

import 'package:audio_notes/features/backup/data/datasources/backup_local_datasource.dart';
import 'package:audio_notes/features/backup/data/repositories/backup_repository_impl.dart';
import 'package:audio_notes/features/backup/data/services/drive_service.dart';
import 'package:audio_notes/features/backup/data/services/encryption_service.dart';
import 'package:audio_notes/features/backup/data/services/export_service.dart';
import 'package:audio_notes/features/backup/domain/entities/restore_strategy.dart';
import 'package:audio_notes/features/tasks/domain/entities/project.dart';
import 'package:audio_notes/features/tasks/domain/repositories/project_repository.dart';
import 'package:audio_notes/features/tasks/domain/repositories/task_repository.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Db implements BackupLocalDatasource {
  final tasks = <String, Map<String, dynamic>>{};
  final projects = <String, Map<String, dynamic>>{
    'inbox': {'id': 'inbox', 'name': 'Inbox'},
  };

  @override
  Future<void> replaceAll({
    required List<Map<String, dynamic>> projects,
    required List<Map<String, dynamic>> tasks,
  }) {
    this.tasks.clear();
    this.projects.removeWhere((id, _) => id != 'inbox');
    return saveAll(projects: projects, tasks: tasks);
  }

  @override
  Future<void> saveAll({
    required List<Map<String, dynamic>> projects,
    required List<Map<String, dynamic>> tasks,
  }) async {
    for (final row in projects) {
      this.projects[row['id'] as String] = row;
    }
    for (final row in tasks) {
      this.tasks[row['id'] as String] = row;
    }
  }

  @override
  Future<Map<String, Map<String, dynamic>>> getExistingTasksById() async =>
      Map.of(tasks);
  @override
  Future<Set<String>> getExistingProjectIds() async => projects.keys.toSet();
}

class _Projects implements ProjectRepository {
  _Projects(this.db);
  final _Db db;

  @override
  Future<List<Project>> getProjects() async => [
        for (final p in db.projects.values)
          Project(
            id: p['id'] as String,
            name: p['name'] as String,
            createdAt: DateTime(2026),
            color: 0,
          ),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Tasks implements TaskRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<String> _file(String name, List<int> bytes) async {
  final dir = await Directory.systemTemp.createTemp('import_test');
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(bytes);
  return f.path;
}

void main() {
  late _Db db;
  late BackupRepositoryImpl repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = _Db();
    repo = BackupRepositoryImpl(
      driveService: DriveService(GoogleSignIn()),
      encryptionService: const EncryptionService(iterations: 10),
      exportService: ExportService(),
      localDatasource: db,
      prefs: await SharedPreferences.getInstance(),
      taskRepository: _Tasks(),
      projectRepository: _Projects(db),
    );
  });

  const header = 'ID,Title,Completed,Priority,Category,Project,Due Date,'
      'Created At';

  test('plain JSON export imports with its projects', () async {
    final path = await _file(
      'export.json',
      utf8.encode(jsonEncode({
        'exported_at': 0,
        'version': '1',
        'projects': [
          {'id': 'p1', 'name': 'Work', 'created_at': 0, 'color': 0},
        ],
        'tasks': [
          {'id': 't1', 'title': 'json_1', 'project_id': 'p1'},
          {'id': 't2', 'title': 'json_2', 'project_id': 'p1'},
        ],
      })),
    );
    final preview = await repo.parseImportFile(path);
    expect(preview.newTaskCount, 2);
    expect(preview.newProjectCount, 1);

    await repo.executeImport(path, RestoreStrategy.merge);
    expect(db.tasks.keys, ['t1', 't2']);
    expect(db.projects.keys, contains('p1'));
  });

  test('gzip backup with a checksum imports', () async {
    final tasks = [
      {'id': 'g1', 'title': 'gz_1'},
    ];
    final data = jsonEncode({'tasks': tasks, 'projects': <Object>[]});
    final payload = {
      'manifest': {
        'db_version': 1,
        'checksum': sha256Hex(data),
      },
      'projects': <Object>[],
      'tasks': tasks,
    };
    final path = await _file(
      'b.gz',
      GZipCodec().encode(utf8.encode(jsonEncode(payload))),
    );
    await repo.executeImport(path, RestoreStrategy.merge);
    expect(db.tasks['g1']?['title'], 'gz_1');
  });

  test('CSV keeps project, due date and quoted line breaks', () async {
    final path = await _file(
      'x.csv',
      utf8.encode('﻿$header\r\n'
          ',"csv, ""one""\nline two",Yes,high,work,Faton,2026-12-10,'
          '2026-12-09\r\n'
          'id2,csv_2,No,bogus,shopping,inbox,,\r\n'),
    );
    final preview = await repo.parseImportFile(path);
    expect(preview.totalTasksInFile, 2);
    expect(preview.newProjectCount, 1);

    await repo.executeImport(path, RestoreStrategy.merge);
    final faton =
        db.projects.values.singleWhere((p) => p['name'] == 'Faton')['id'];
    final one = db.tasks.values.singleWhere((t) => t['id'] != 'id2');
    expect(one['title'], 'csv, "one"\nline two');
    expect(one['is_completed'], 1);
    expect(one['priority'], 'high');
    expect(one['project_id'], faton);
    expect(one['due_date'], DateTime(2026, 12, 10).millisecondsSinceEpoch);
    final two = db.tasks['id2']!;
    expect(two['priority'], 'none');
    expect(two['category'], 'shopping');
    expect(two['project_id'], 'inbox');
  });

  test('CSV replace keeps fields the CSV does not carry', () async {
    db.tasks['id1'] = {'id': 'id1', 'title': 'old', 'subtasks': '[{"x":1}]'};
    final path = await _file(
      'y.csv',
      utf8.encode('$header\nid1,new,No,low,other,,,\n'),
    );
    await repo.executeImport(path, RestoreStrategy.replace);
    expect(db.tasks['id1']?['title'], 'new');
    expect(db.tasks['id1']?['subtasks'], '[{"x":1}]');
  });

  test('a file that is not AudioNotes data is rejected', () async {
    final path = await _file('z.json', utf8.encode('[1, 2]'));
    expect(repo.parseImportFile(path), throwsFormatException);
  });

  test('replacing with a damaged file keeps the current tasks', () async {
    db.tasks['mine'] = {'id': 'mine', 'title': 'mine'};
    final path = await _file(
      'bad.json',
      utf8.encode(jsonEncode({
        'tasks': [
          {'id': 'ok', 'title': 'ok'},
          {'id': 'bad', 'title': null},
        ],
      })),
    );
    await expectLater(
      repo.executeImport(path, RestoreStrategy.replace),
      throwsFormatException,
    );
    expect(db.tasks.keys, ['mine']);
  });

  test('columns the app does not know are dropped', () async {
    final path = await _file(
      'extra.json',
      utf8.encode(jsonEncode({
        'tasks': [
          {'id': 'a', 'title': 'a', 'title) VALUES (1);--': 'x'},
        ],
      })),
    );
    await repo.executeImport(path, RestoreStrategy.replace);
    expect(db.tasks['a']!.keys, isNot(contains('title) VALUES (1);--')));
  });

  // The sample files handed to the user, if present.
  for (final name in ['test_json.json', 'test_csv.csv', 'test_gz.gz']) {
    final file = File('check/$name');
    test('sample $name', () async {
      final preview = await repo.parseImportFile(file.path);
      expect(preview.totalTasksInFile, 2);
      await repo.executeImport(file.path, RestoreStrategy.merge);
      final prefix = name.split('_')[1].split('.').first;
      expect(db.tasks.values.map((t) => t['title']).toSet(),
          {'${prefix}_1', '${prefix}_2'});
      expect(
          db.projects.values.map((p) => p['name']), contains('Тест импорта'));
    }, skip: !file.existsSync());
  }
}

String sha256Hex(String s) => sha256.convert(utf8.encode(s)).toString();
