import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/sync_queue_entry.dart';

abstract class SyncQueueLocalDatasource {
  Future<void> insert(SyncQueueEntry entry);
  Future<List<SyncQueueEntry>> getPending();
  Future<void> delete(String id);
  Future<void> incrementRetry(String id);
}

class SyncQueueLocalDatasourceImpl implements SyncQueueLocalDatasource {
  static const _tableName = 'sync_queue';
  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.dbName);
    _db = await openDatabase(path);
    return _db!;
  }

  @override
  Future<void> insert(SyncQueueEntry entry) async {
    final db = await _database;
    await db.insert(
      _tableName,
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<SyncQueueEntry>> getPending() async {
    final db = await _database;
    final rows = await db.query(
      _tableName,
      where: 'retry_count < 5',
      orderBy: 'created_at ASC',
    );
    return rows.map(SyncQueueEntry.fromMap).toList();
  }

  @override
  Future<void> delete(String id) async {
    final db = await _database;
    await db.delete(_tableName, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> incrementRetry(String id) async {
    final db = await _database;
    await db.rawUpdate(
      'UPDATE $_tableName SET retry_count = retry_count + 1 WHERE id = ?',
      [id],
    );
  }
}
