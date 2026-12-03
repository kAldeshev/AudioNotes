import 'dart:convert';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/notion_entities.dart';
import '../../domain/repositories/notion_repositories.dart';

/// The table is created by the task datasource migrations, so tasks must be
/// read at least once before this class is used.
class NotionLinkDatasource implements NotionLinkRepository {
  static const tableName = 'notion_links';
  static const createTableSQL = '''
    CREATE TABLE IF NOT EXISTS $tableName (
      task_id TEXT NOT NULL,
      data_source_id TEXT NOT NULL,
      page_id TEXT NOT NULL,
      base TEXT NOT NULL,
      remote_edited_at INTEGER NOT NULL,
      pending_delete INTEGER NOT NULL DEFAULT 0,
      detached INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (task_id, data_source_id)
    )
  ''';

  Future<Database>? _db;

  Future<Database> get _database => _db ??= _open();

  Future<Database> _open() async =>
      openDatabase(join(await getDatabasesPath(), AppConstants.dbName));

  @override
  Future<List<NotionLink>> getLinks() async {
    final db = await _database;
    final rows = await db.query(tableName);
    return rows
        .map((r) => NotionLink(
              taskId: r['task_id'] as String,
              pageId: r['page_id'] as String,
              dataSourceId: r['data_source_id'] as String,
              base: (jsonDecode(r['base'] as String) as Map<String, dynamic>)
                  .cast<String, String?>(),
              remoteEditedAt: DateTime.fromMillisecondsSinceEpoch(
                r['remote_edited_at'] as int,
              ),
              pendingDelete: r['pending_delete'] == 1,
              detached: r['detached'] == 1,
            ))
        .toList();
  }

  @override
  Future<void> save(NotionLink link) async {
    final db = await _database;
    await db.transaction((txn) async {
      final values = {
        'task_id': link.taskId,
        'data_source_id': link.dataSourceId,
        'page_id': link.pageId,
        'base': jsonEncode(link.base),
        'remote_edited_at': link.remoteEditedAt.millisecondsSinceEpoch,
        'detached': link.detached ? 1 : 0,
      };
      // Update in place: a deletion marked mid-sync must not be lost.
      final updated = await txn.update(
        tableName,
        values,
        where: 'task_id = ? AND data_source_id = ?',
        whereArgs: [link.taskId, link.dataSourceId],
      );
      if (updated == 0) await txn.insert(tableName, values);
    });
  }

  @override
  Future<void> relink(String taskId, String newTaskId) async {
    final db = await _database;
    await db.update(
      tableName,
      {'task_id': newTaskId},
      where: 'task_id = ?',
      whereArgs: [taskId],
    );
  }

  @override
  Future<void> markDeleted(String taskId) async {
    final db = await _database;
    await db.update(
      tableName,
      {'pending_delete': 1},
      where: 'task_id = ?',
      whereArgs: [taskId],
    );
  }

  @override
  Future<void> delete(String taskId, String dataSourceId) async {
    final db = await _database;
    await db.delete(
      tableName,
      where: 'task_id = ? AND data_source_id = ?',
      whereArgs: [taskId, dataSourceId],
    );
  }
}
