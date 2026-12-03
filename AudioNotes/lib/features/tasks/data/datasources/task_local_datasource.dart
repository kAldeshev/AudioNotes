import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../notion_sync/data/datasources/notion_link_datasource.dart';
import '../models/project_model.dart';
import '../models/task_model.dart';

abstract class TaskLocalDatasource {
  Future<List<TaskModel>> getAllTasks();
  Future<void> insertTask(TaskModel task);
  Future<void> updateTask(TaskModel task);
  Future<void> deleteTask(String id);
  Future<void> upsertTask(TaskModel task);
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
        await db.execute(ProjectModel.createTableSQL);
        await db.insert(ProjectModel.tableName, {
          'id': AppConstants.inboxProjectId,
          'name': 'Inbox',
          'created_at': 0,
          'color': 0,
        });
        await db.execute('''CREATE TABLE IF NOT EXISTS sync_queue (
          id TEXT PRIMARY KEY,
          task_id TEXT NOT NULL,
          operation TEXT NOT NULL,
          payload TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          retry_count INTEGER NOT NULL DEFAULT 0
        )''');
        await db.execute('''CREATE TABLE IF NOT EXISTS ai_conversations (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          messages TEXT NOT NULL DEFAULT '[]',
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )''');
        await db.execute(NotionLinkDatasource.createTableSQL);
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
        if (oldVersion < 4) {
          await db.execute(ProjectModel.createTableSQL);
          await db.insert(ProjectModel.tableName, {
            'id': AppConstants.inboxProjectId,
            'name': 'Inbox',
            'created_at': 0,
            'color': 0,
          });
          await db.execute(
              "ALTER TABLE ${TaskModel.tableName} ADD COLUMN project_id TEXT NOT NULL DEFAULT '${AppConstants.inboxProjectId}'");
        }
        if (oldVersion < 5) {
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN calendar_event_id TEXT');
          await db.execute(
              "ALTER TABLE ${TaskModel.tableName} ADD COLUMN calendar_sync_state TEXT NOT NULL DEFAULT 'noCalendarEvent'");
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN last_modified INTEGER NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN last_synced INTEGER');
          await db.execute('''CREATE TABLE IF NOT EXISTS sync_queue (
            id TEXT PRIMARY KEY,
            task_id TEXT NOT NULL,
            operation TEXT NOT NULL,
            payload TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            retry_count INTEGER NOT NULL DEFAULT 0
          )''');
        }
        if (oldVersion < 6) {
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN is_recurring INTEGER NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN rrule TEXT');
          await db.execute(
              "ALTER TABLE ${TaskModel.tableName} ADD COLUMN recurrence_exceptions TEXT NOT NULL DEFAULT '[]'");
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN parent_recurring_task_id TEXT');
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN occurrence_date INTEGER');
          await db.execute(
              'ALTER TABLE ${TaskModel.tableName} ADD COLUMN is_occurrence INTEGER NOT NULL DEFAULT 0');
        }
        if (oldVersion < 7) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS ai_conversations (
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              messages TEXT NOT NULL DEFAULT '[]',
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
        }
        if (oldVersion < 8) {
          await db.execute(
              'ALTER TABLE ${ProjectModel.tableName} ADD COLUMN owner_id TEXT');
          await db.execute(
              'ALTER TABLE ${ProjectModel.tableName} ADD COLUMN owner_email TEXT');
          await db.execute(
              'ALTER TABLE ${ProjectModel.tableName} ADD COLUMN owner_display_name TEXT');
          await db.execute(
              'ALTER TABLE ${ProjectModel.tableName} ADD COLUMN is_shared INTEGER NOT NULL DEFAULT 0');
          await db.execute(
              "ALTER TABLE ${ProjectModel.tableName} ADD COLUMN member_ids TEXT NOT NULL DEFAULT '[]'");
          await db.execute(
              'ALTER TABLE ${ProjectModel.tableName} ADD COLUMN last_modified INTEGER');
        }
        if (oldVersion < 9) {
          await db.execute(
            'ALTER TABLE ${TaskModel.tableName} ADD COLUMN completed_at INTEGER',
          );
          await db.execute('''
            UPDATE ${TaskModel.tableName}
            SET completed_at = CASE
              WHEN last_modified > 0 THEN last_modified
              ELSE created_at
            END
            WHERE is_completed = 1 AND completed_at IS NULL
          ''');
        }
        if (oldVersion < 10) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS ai_conversations (
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              messages TEXT NOT NULL DEFAULT '[]',
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
        }
        if (oldVersion < 11) {
          await db.execute(NotionLinkDatasource.createTableSQL);
        }
        if (oldVersion < 12) {
          for (final column in const [
            'recurrence_at INTEGER',
            "description TEXT NOT NULL DEFAULT ''",
            'status TEXT',
            'assignee_ids TEXT',
          ]) {
            await db.execute(
                'ALTER TABLE ${TaskModel.tableName} ADD COLUMN $column');
          }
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

  @override
  Future<void> upsertTask(TaskModel task) async {
    final db = await _database;
    await db.insert(
      TaskModel.tableName,
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
