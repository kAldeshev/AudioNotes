import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/notion_entities.dart';
import '../../domain/entities/tracker_info.dart';
import '../../domain/repositories/notion_repositories.dart';
import '../../domain/services/task_snapshot.dart';
import 'notion_schema.dart';

class NotionApiGateway implements NotionGateway {
  NotionApiGateway(this._client);

  static const _host = 'api.notion.com';
  static const _version = '2025-09-03';
  // The move endpoint is newer than the version used everywhere else.
  static const moveVersion = '2026-03-11';
  static const _maxAttempts = 3;

  final http.Client _client;

  @override
  Future<List<NotionDataSource>> listDataSources(String token) async {
    final items = await paginate(token, '/v1/search', {
      'filter': {'property': 'object', 'value': 'data_source'},
    });
    return items.where((i) => i['in_trash'] != true).map((item) {
      final title = plainText(item['title']);
      return NotionDataSource(
        id: item['id'] as String,
        title: title.isEmpty ? 'Untitled' : title,
      );
    }).toList();
  }

  @override
  Future<NotionTracker> openTracker(String token, String dataSourceId) async {
    final json = await send(token, 'GET', '/v1/data_sources/$dataSourceId');
    final schema =
        NotionSchema.fromJson(json['properties'] as Map<String, dynamic>);
    var info = schema.info;
    if (info.hasAssignee) {
      final people = await _listPeople(token);
      final creator =
          (json['created_by'] as Map<String, dynamic>?)?['id'] as String?;
      info = info.withPeople(
        people,
        // Notion has no owner field, so the creator stands in for it.
        creator ?? (people.length == 1 ? people.keys.single : null),
      );
    }
    return _NotionApiTracker(this, token, dataSourceId, schema, info);
  }

  /// Empty when the integration may not read user information.
  Future<Map<String, String>> _listPeople(String token) async {
    final people = <String, String>{};
    try {
      String? cursor;
      do {
        final json = await send(token, 'GET', '/v1/users', query: {
          'page_size': '100',
          if (cursor != null) 'start_cursor': cursor,
        });
        for (final u in (json['results'] as List<dynamic>)
            .cast<Map<String, dynamic>>()) {
          if (u['type'] == 'person') {
            people[u['id'] as String] = u['name'] as String? ?? 'Notion user';
          }
        }
        cursor =
            json['has_more'] == true ? json['next_cursor'] as String? : null;
      } while (cursor != null);
    } on NotionException catch (e) {
      if (e.statusCode == null || {401, 429}.contains(e.statusCode)) rethrow;
    }
    return people;
  }

  Future<List<Map<String, dynamic>>> paginate(
    String token,
    String path,
    Map<String, dynamic> body,
  ) async {
    final items = <Map<String, dynamic>>[];
    String? cursor;
    do {
      final json = await send(token, 'POST', path, body: {
        ...body,
        'page_size': 100,
        if (cursor != null) 'start_cursor': cursor,
      });
      items.addAll(
          (json['results'] as List<dynamic>).cast<Map<String, dynamic>>());
      cursor = json['has_more'] == true ? json['next_cursor'] as String? : null;
    } while (cursor != null);
    return items;
  }

  Future<Map<String, dynamic>> send(
    String token,
    String method,
    String path, {
    Map<String, dynamic>? body,
    String version = _version,
    Map<String, String>? query,
  }) async {
    for (var attempt = 1;; attempt++) {
      final request = http.Request(method, Uri.https(_host, path, query))
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'Notion-Version': version,
          'Content-Type': 'application/json',
        });
      if (body != null) request.body = jsonEncode(body);

      final http.Response response;
      try {
        response = await _client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        throw const NotionException('Could not reach Notion.');
      }

      if (response.statusCode == 429 && attempt < _maxAttempts) {
        final wait = int.tryParse(response.headers['retry-after'] ?? '') ?? 1;
        await Future<void>.delayed(Duration(seconds: wait.clamp(1, 30)));
        continue;
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return jsonDecode(utf8.decode(response.bodyBytes))
            as Map<String, dynamic>;
      }
      throw NotionException(
        switch (response.statusCode) {
          401 => 'Notion rejected the token. Check the integration secret.',
          403 => 'The integration needs read, insert and update access.',
          404 => 'Not found. Share the database with the integration.',
          429 => 'Notion is rate limiting requests. Try again later.',
          _ => 'Notion error ${response.statusCode}'
              '${_reason(response.bodyBytes)}.',
        },
        statusCode: response.statusCode,
      );
    }
  }
}

/// Notion's own explanation, such as a value that does not fit a column.
String _reason(List<int> body) {
  try {
    final json = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    final message = json['message'];
    return message is String && message.isNotEmpty ? ': $message' : '';
  } catch (_) {
    return '';
  }
}

class _NotionApiTracker implements NotionTracker {
  _NotionApiTracker(
    this._api,
    this._token,
    this._dataSourceId,
    this._schema,
    this.info,
  );

  final NotionApiGateway _api;
  final String _token;
  final String _dataSourceId;
  final NotionSchema _schema;

  @override
  final TrackerInfo info;

  @override
  Future<List<NotionPage>> fetchPages() async {
    final items = await _api.paginate(
      _token,
      '/v1/data_sources/$_dataSourceId/query',
      const {},
    );
    return items.where((i) => i['object'] == 'page').map(_parse).toList();
  }

  @override
  Future<NotionPage?> fetchPage(String pageId) async {
    try {
      return _parse(await _api.send(_token, 'GET', '/v1/pages/$pageId'));
    } on NotionException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<NotionPage> createPage(SyncSnapshot snapshot) async =>
      _parse(await _api.send(_token, 'POST', '/v1/pages', body: {
        'parent': {'type': 'data_source_id', 'data_source_id': _dataSourceId},
        'properties': _schema.encode(snapshot),
      }));

  @override
  Future<NotionPage> updatePage(String pageId, SyncSnapshot changes) async =>
      _parse(await _api.send(_token, 'PATCH', '/v1/pages/$pageId', body: {
        'properties': _schema.encode(changes),
      }));

  @override
  Future<List<NotionTodo>> fetchTodos(String pageId) async {
    final todos = <NotionTodo>[];
    String? cursor;
    do {
      final json = await _api.send(
        _token,
        'GET',
        '/v1/blocks/$pageId/children',
        query: {
          'page_size': '100',
          if (cursor != null) 'start_cursor': cursor,
        },
      );
      for (final b
          in (json['results'] as List<dynamic>).cast<Map<String, dynamic>>()) {
        if (b['type'] != 'to_do') continue;
        final todo = b['to_do'] as Map<String, dynamic>;
        todos.add(NotionTodo(
          b['id'] as String,
          normalizeTitle(plainText(todo['rich_text'])),
          done: todo['checked'] == true,
        ));
      }
      cursor = json['has_more'] == true ? json['next_cursor'] as String? : null;
    } while (cursor != null);
    return todos;
  }

  @override
  Future<List<String>> appendTodos(
    String pageId,
    List<NotionTodo> todos,
  ) async {
    final ids = <String>[];
    for (var i = 0; i < todos.length; i += 100) {
      final json = await _api.send(
        _token,
        'PATCH',
        '/v1/blocks/$pageId/children',
        body: {
          'children': [
            for (final t in todos.skip(i).take(100))
              {
                'object': 'block',
                'type': 'to_do',
                'to_do': {'rich_text': richText(t.title), 'checked': t.done},
              },
          ],
        },
      );
      ids.addAll((json['results'] as List<dynamic>)
          .map((b) => (b as Map<String, dynamic>)['id'] as String));
    }
    return ids;
  }

  @override
  Future<void> updateTodo(String blockId, {String? title, bool? done}) async {
    try {
      await _api.send(_token, 'PATCH', '/v1/blocks/$blockId', body: {
        'to_do': {
          if (title != null) 'rich_text': richText(title),
          if (done != null) 'checked': done,
        },
      });
    } on NotionException catch (e) {
      // Deleted in Notion: nothing left to update.
      if (!e.isArchived) rethrow;
    }
  }

  @override
  Future<void> deleteTodo(String blockId) async {
    try {
      await _api.send(_token, 'DELETE', '/v1/blocks/$blockId');
    } on NotionException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
  }

  @override
  Future<void> movePageHere(String pageId) => _api.send(
        _token,
        'POST',
        '/v1/pages/$pageId/move',
        body: {
          'parent': {
            'type': 'data_source_id',
            'data_source_id': _dataSourceId,
          },
          // Never add columns to the user's database.
          'missing_properties': 'omit',
        },
        version: NotionApiGateway.moveVersion,
      );

  @override
  Future<void> trashPage(String pageId) async {
    try {
      await _api
          .send(_token, 'PATCH', '/v1/pages/$pageId', body: {'in_trash': true});
    } on NotionException catch (e) {
      // Gone or already in the trash: the delete is done either way.
      if (e.statusCode != 404 && !e.isArchived) rethrow;
    }
  }

  NotionPage _parse(Map<String, dynamic> json) => NotionPage(
        id: json['id'] as String,
        lastEdited: DateTime.parse(json['last_edited_time'] as String),
        inTrash: json['in_trash'] == true || json['archived'] == true,
        snapshot: _schema.decode(json['properties'] as Map<String, dynamic>),
        isDone: _schema.isDone(json['properties'] as Map<String, dynamic>),
      );
}
