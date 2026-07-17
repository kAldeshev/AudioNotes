import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../tasks/data/models/project_model.dart';
import '../../../tasks/data/models/task_model.dart';

abstract class BackupLocalDatasource {
  Future<void> clearAllTasks();
  Future<void> clearAllCustomProjects();
  Future<void> batchInsertProjects(List<Map<String, dynamic>> rows);
  Future<void> batchInsertTasks(List<Map<String, dynamic>> rows);
  Future<void> upsertTask(Map<String, dynamic> row);
  Future<void> upsertProject(Map<String, dynamic> row);
  Future<Map<String, Map<String, dynamic>>> getExistingTasksById();
  Future<Set<String>> getExistingProjectIds();
}

class BackupLocalDatasourceImpl implements BackupLocalDatasource {
  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.dbName);
    _db = await openDatabase(path);
    return _db!;
  }

  @override
  Future<void> clearAllTasks() async {
    final db = await _database;
    await db.delete(TaskModel.tableName);
  }

  @override
  Future<void> clearAllCustomProjects() async {
    final db = await _database;
    await db.delete(
      ProjectModel.tableName,
      where: 'id != ?',
      whereArgs: [AppConstants.inboxProjectId],
    );
  }

  @override
  Future<void> batchInsertProjects(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final db = await _database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          ProjectModel.tableName,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<void> batchInsertTasks(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final db = await _database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          TaskModel.tableName,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<void> upsertTask(Map<String, dynamic> row) async {
    final db = await _database;
    await db.insert(
      TaskModel.tableName,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> upsertProject(Map<String, dynamic> row) async {
    final db = await _database;
    await db.insert(
      ProjectModel.tableName,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<Map<String, Map<String, dynamic>>> getExistingTasksById() async {
    final db = await _database;
    final rows = await db.query(TaskModel.tableName);
    return {for (final row in rows) row['id'] as String: row};
  }

  @override
  Future<Set<String>> getExistingProjectIds() async {
    final db = await _database;
    final rows = await db.query(
      ProjectModel.tableName,
      columns: ['id'],
    );
    return {for (final row in rows) row['id'] as String};
  }
}
