import 'dart:convert';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/ai_conversation.dart';
import '../../domain/entities/ai_message.dart';

abstract class ConversationLocalDatasource {
  Future<void> save(AIConversation conversation);
  Future<void> update(AIConversation conversation);
  Future<AIConversation?> load(String id);
  Future<List<AIConversation>> list();
  Future<void> delete(String id);
  Future<void> deleteAll();
}

class ConversationLocalDatasourceImpl implements ConversationLocalDatasource {
  Database? _db;

  static const String _table = 'ai_conversations';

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
      onOpen: (db) async {
        // Keep AI history available for databases where the table was skipped
        // by an earlier create/upgrade path.
        await db.execute('''CREATE TABLE IF NOT EXISTS ai_conversations (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          messages TEXT NOT NULL DEFAULT '[]',
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )''');
      },
    );
  }

  @override
  Future<void> save(AIConversation conversation) async {
    final db = await _database;
    await db.insert(
      _table,
      _toRow(conversation),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> update(AIConversation conversation) async {
    final db = await _database;
    await db.update(
      _table,
      _toRow(conversation),
      where: 'id = ?',
      whereArgs: [conversation.id],
    );
  }

  @override
  Future<AIConversation?> load(String id) async {
    final db = await _database;
    final rows = await db.query(_table, where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  @override
  Future<List<AIConversation>> list() async {
    final db = await _database;
    final rows = await db.query(_table, orderBy: 'updated_at DESC');
    return rows.map(_fromRow).toList();
  }

  @override
  Future<void> delete(String id) async {
    final db = await _database;
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> deleteAll() async {
    final db = await _database;
    await db.delete(_table);
  }

  Map<String, dynamic> _toRow(AIConversation c) => {
        'id': c.id,
        'title': c.title,
        'messages': jsonEncode(c.messages.map((m) => m.toMap()).toList()),
        'created_at': c.createdAt.millisecondsSinceEpoch,
        'updated_at': c.updatedAt.millisecondsSinceEpoch,
      };

  AIConversation _fromRow(Map<String, dynamic> row) {
    final rawMessages = jsonDecode(row['messages'] as String) as List<dynamic>;
    final messages = rawMessages
        .whereType<Map<String, dynamic>>()
        .map(AIMessage.fromMap)
        .toList();
    return AIConversation(
      id: row['id'] as String,
      title: row['title'] as String,
      messages: messages,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
    );
  }
}
