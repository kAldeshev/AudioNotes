import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../models/project_model.dart';
import '../models/task_model.dart';

abstract class ProjectLocalDatasource {
  Future<List<ProjectModel>> getAllProjects();
  Future<void> insertProject(ProjectModel project);
  Future<void> updateProject(ProjectModel project);
  Future<void> deleteProject(String id);
  Future<void> migrateTasksToInbox(String fromProjectId);
}

class ProjectLocalDatasourceImpl implements ProjectLocalDatasource {
  Database? _db;

  // sqflite caches by path, so this returns the same DB instance as TaskLocalDatasourceImpl.
  Future<Database> get _database async {
    if (_db != null) return _db!;
    final path = join(await getDatabasesPath(), AppConstants.dbName);
    _db = await openDatabase(path);
    return _db!;
  }

  @override
  Future<List<ProjectModel>> getAllProjects() async {
    final db = await _database;
    final rows =
        await db.query(ProjectModel.tableName, orderBy: 'created_at ASC');
    return rows.map(ProjectModel.fromMap).toList();
  }

  @override
  Future<void> insertProject(ProjectModel project) async {
    final db = await _database;
    await db.insert(
      ProjectModel.tableName,
      project.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> updateProject(ProjectModel project) async {
    final db = await _database;
    await db.update(
      ProjectModel.tableName,
      project.toMap(),
      where: 'id = ?',
      whereArgs: [project.id],
    );
  }

  @override
  Future<void> deleteProject(String id) async {
    final db = await _database;
    await db.delete(ProjectModel.tableName, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> migrateTasksToInbox(String fromProjectId) async {
    final db = await _database;
    await db.update(
      TaskModel.tableName,
      {'project_id': AppConstants.inboxProjectId},
      where: 'project_id = ?',
      whereArgs: [fromProjectId],
    );
  }
}
