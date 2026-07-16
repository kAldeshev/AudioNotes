import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../models/task_model.dart';

abstract class TaskLocalDatasource {
  Future<List<TaskModel>> getAllTasks();
  Future<void> insertTask(TaskModel task);
  Future<void> updateTask(TaskModel task);
  Future<void> deleteTask(String id);
}

class TaskLocalDatasourceImpl implements TaskLocalDatasource {
  Database? _db;

  Future<Database> get _database async {
    _db ??= await _openDatabase();
    return _db!;
  }

  Future<Database> _openDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.dbName);

    return openDatabase(
      path,
      version: AppConstants.dbVersion,
      onCreate: (db, version) async {
        await db.execute(TaskModel.createTableSQL);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN due_date INTEGER');
          await db.execute(
              "ALTER TABLE ${TaskModel.tableName} ADD COLUMN priority TEXT NOT NULL DEFAULT 'none'");
          await db.execute(
              "ALTER TABLE ${TaskModel.tableName} ADD COLUMN subtasks TEXT NOT NULL DEFAULT '[]'");
        }
        if (oldVersion < 3) {
          await db.execute(
              "ALTER TABLE ${TaskModel.tableName} ADD COLUMN category TEXT NOT NULL DEFAULT 'other'");
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN reminder_at INTEGER');
        }
      },
    );
  }

  @override
  Future<List<TaskModel>> getAllTasks() async {
    final db = await _database;
    final rows = await db.query(
      TaskModel.tableName,
      orderBy: 'created_at DESC',
    );
    return rows.map(TaskModel.fromMap).toList();
  }

  @override
  Future<void> insertTask(TaskModel task) async {
    final db = await _database;
    await db.insert(
      TaskModel.tableName,
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> updateTask(TaskModel task) async {
    final db = await _database;
    await db.update(
      TaskModel.tableName,
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  @override
  Future<void> deleteTask(String id) async {
    final db = await _database;
    await db.delete(
      TaskModel.tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
