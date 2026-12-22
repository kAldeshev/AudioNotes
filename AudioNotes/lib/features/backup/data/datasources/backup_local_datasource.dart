import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../tasks/data/models/project_model.dart';
import '../../../tasks/data/models/task_model.dart';

abstract class BackupLocalDatasource {
  /// Replaces all tasks and projects. Nothing changes if a row fails.
  Future<void> replaceAll({
    required List<Map<String, dynamic>> projects,
    required List<Map<String, dynamic>> tasks,
  });

  /// Adds or overwrites these rows. Nothing changes if a row fails.
  Future<void> saveAll({
    required List<Map<String, dynamic>> projects,
    required List<Map<String, dynamic>> tasks,
  });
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
  Future<void> replaceAll({
    required List<Map<String, dynamic>> projects,
    required List<Map<String, dynamic>> tasks,
  }) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.delete(TaskModel.tableName);
      await txn.delete(
        ProjectModel.tableName,
        where: 'id != ?',
        whereArgs: [AppConstants.inboxProjectId],
      );
      await _insert(txn, projects, tasks);
    });
  }

  @override
  Future<void> saveAll({
    required List<Map<String, dynamic>> projects,
    required List<Map<String, dynamic>> tasks,
  }) async {
    final db = await _database;
    await db.transaction((txn) => _insert(txn, projects, tasks));
  }

  Future<void> _insert(
    Transaction txn,
    List<Map<String, dynamic>> projects,
    List<Map<String, dynamic>> tasks,
  ) async {
    final batch = txn.batch();
    for (final (table, rows) in [
      (ProjectModel.tableName, projects),
      (TaskModel.tableName, tasks),
    ]) {
      for (final row in rows) {
        batch.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
    await batch.commit(noResult: true);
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
