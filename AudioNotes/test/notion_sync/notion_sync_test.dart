import 'dart:convert';

import 'package:audio_notes/features/notion_sync/data/services/notion_api_gateway.dart';
import 'package:audio_notes/features/notion_sync/data/services/notion_sync_service_impl.dart';
import 'package:audio_notes/features/notion_sync/domain/entities/notion_entities.dart';
import 'package:audio_notes/features/notion_sync/domain/repositories/notion_repositories.dart';
import 'package:audio_notes/features/notion_sync/domain/services/snapshot_merger.dart';
import 'package:audio_notes/features/tasks/domain/entities/priority.dart';
import 'package:audio_notes/features/tasks/domain/entities/project.dart';
import 'package:audio_notes/features/tasks/domain/entities/subtask.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:audio_notes/features/tasks/domain/repositories/project_repository.dart';
import 'package:audio_notes/features/tasks/domain/repositories/task_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeTasks implements TaskRepository {
  final items = <String, Task>{};
  @override
  Future<List<Task>> getTasks() async => items.values.toList();
  @override
  Future<void> addTask(Task task) async => items[task.id] = task;
  @override
  Future<void> updateTask(Task task) async => items[task.id] = task;
  @override
  Future<void> deleteTask(String id) async => items.remove(id);
}

class FakeProjects implements ProjectRepository {
  List<Project> items = [
    for (final id in ['inbox', 'work', 'home'])
      Project(id: id, name: id, createdAt: DateTime(2026), color: 0),
  ];
  @override
  Future<List<Project>> getProjects() async => items;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeLinks implements NotionLinkRepository {
  final items = <String, NotionLink>{};
  final deleted = <String>{};
  @override
  Future<List<NotionLink>> getLinks() async => items.values
      .map((l) => NotionLink(
          taskId: l.taskId,
          pageId: l.pageId,
          dataSourceId: l.dataSourceId,
          base: l.base,
          remoteEditedAt: l.remoteEditedAt,
          detached: l.detached,
          pendingDelete: deleted.contains(l.taskId)))
      .toList();
  @override
  Future<void> save(NotionLink link) async =>
      items['${link.taskId}/${link.dataSourceId}'] = link;
  @override
  Future<void> relink(String taskId, String newTaskId) async {
    for (final l in items.values.where((l) => l.taskId == taskId).toList()) {
      items.remove('${l.taskId}/${l.dataSourceId}');
      await save(NotionLink(
          taskId: newTaskId,
          pageId: l.pageId,
          dataSourceId: l.dataSourceId,
          base: l.base,
          remoteEditedAt: l.remoteEditedAt));
    }
  }

  @override
  Future<void> markDeleted(String taskId) async => deleted.add(taskId);
  @override
  Future<void> delete(String taskId, String dataSourceId) async =>
      items.remove('$taskId/$dataSourceId');
}

/// Minimal in-memory Notion server.
class FakeNotion {
  final pages = <String, Map<String, dynamic>>{};
  final writes = <http.Request>[];
  final broken = <String>{};
  final blocks = <String, List<Map<String, dynamic>>>{};
  bool assignable = true;
  int moves = 0;
  int _blockId = 0;
  int _clock = 0;

  Map<String, dynamic> put(String id, Map<String, dynamic> props,
      {String ds = 'ds'}) {
    final page = pages.putIfAbsent(
        id,
        () => {
              'object': 'page',
              'id': id,
              'in_trash': false,
              'ds': ds,
              'properties': <String, dynamic>{
                'Name': {'title': <dynamic>[]},
                'Status': status('Backlog'),
                'Due': {'date': null},
                'Priority': {'select': null},
                'Description': {'rich_text': <dynamic>[]},
                'Assignee': {'people': <dynamic>[]},
              },
            });
    for (final e in props.entries) {
      var v = e.value as Map<String, dynamic>;
      if (v['title'] is List) {
        v = {
          'title': [
            for (final t in v['title'] as List<dynamic>)
              {
                'plain_text': ((t as Map<String, dynamic>)['text']
                    as Map<String, dynamic>)['content'],
              },
          ],
        };
      }
      if (v['rich_text'] is List) {
        v = {
          'rich_text': [
            for (final t in v['rich_text'] as List<dynamic>)
              {
                'plain_text': ((t as Map<String, dynamic>)['text']
                    as Map<String, dynamic>)['content'],
              },
          ],
        };
      }
      (page['properties'] as Map<String, dynamic>)[e.key] = v;
    }
    page['last_edited_time'] =
        DateTime.utc(2030).add(Duration(minutes: _clock++)).toIso8601String();
    return page;
  }

  void addTodo(String pageId, String text, {bool done = false}) {
    blocks.putIfAbsent(pageId, () => []).add({
      'id': 'b${_blockId++}',
      'type': 'to_do',
      'to_do': {
        'rich_text': [
          {'plain_text': text},
        ],
        'checked': done,
      },
    });
    if (pages.containsKey(pageId)) put(pageId, const {});
  }

  Map<String, bool> todos(String pageId) => {
        for (final b in blocks[pageId] ?? const <Map<String, dynamic>>[])
          if (b['type'] == 'to_do') textOf(b): todoOf(b)['checked'] as bool,
      };

  Map<String, dynamic> todoOf(Map<String, dynamic> b) =>
      b['to_do'] as Map<String, dynamic>;

  String textOf(Map<String, dynamic> b) =>
      ((todoOf(b)['rich_text'] as List<dynamic>).first
          as Map<String, dynamic>)['plain_text'] as String;

  http.Response handleBlocks(http.Request r) {
    final parts = r.url.path.split('/');
    final id = parts[3];
    http.Response ok(Object o) =>
        http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
    if (r.method == 'GET') {
      return ok(
          {'results': blocks[id] ?? const <dynamic>[], 'has_more': false});
    }
    if (parts.length > 4) {
      final before = blocks[id]?.length ?? 0;
      for (final c in (jsonDecode(r.body) as Map)['children'] as List) {
        final todo = (c as Map)['to_do'] as Map;
        addTodo(
            id,
            (((todo['rich_text'] as List).first as Map)['text']
                as Map)['content'] as String,
            done: todo['checked'] as bool);
      }
      return ok({'results': blocks[id]!.sublist(before)});
    }
    for (final list in blocks.values) {
      final i = list.indexWhere((b) => b['id'] == id);
      if (i < 0) continue;
      if (r.method == 'DELETE') {
        list.removeAt(i);
      } else {
        final change = (jsonDecode(r.body) as Map)['to_do'] as Map;
        if (change['checked'] != null) {
          todoOf(list[i])['checked'] = change['checked'];
        }
      }
    }
    return ok({'id': id});
  }

  Future<http.Response> handle(http.Request r) async {
    http.Response ok(Object o) =>
        http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
    final path = r.url.path;
    if (path.startsWith('/v1/blocks/')) return handleBlocks(r);
    if (path == '/v1/users') {
      return ok({
        'results': [
          {'id': 'u1', 'type': 'person', 'name': 'Owner'},
          {'id': 'bot', 'type': 'bot', 'name': 'Bot'},
        ],
        'has_more': false,
      });
    }
    if (!assignable && r.body.contains('"people":[{')) {
      return http.Response('{}', 400);
    }
    if (path.endsWith('/move')) {
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      final page = put(path.split('/')[3], const {});
      page['ds'] = (body['parent'] as Map<String, dynamic>)['data_source_id'];
      moves++;
      return ok({'object': 'page', 'id': page['id']});
    }
    if (path.endsWith('/query')) {
      return ok({
        'results': pages.values
            .where(
                (p) => p['in_trash'] != true && path.contains('/${p['ds']}/'))
            .toList(),
        'has_more': false,
      });
    }
    if (broken.any(path.contains)) return http.Response('{}', 404);
    if (path.startsWith('/v1/data_sources/')) {
      return ok({
        'created_by': {'object': 'user', 'id': 'u1'},
        'properties': {
          'Description': {
            'type': 'rich_text',
            'rich_text': <String, dynamic>{},
          },
          'Assignee': {'type': 'people', 'people': <String, dynamic>{}},
          'Name': {'type': 'title', 'title': <String, dynamic>{}},
          'Due': {'type': 'date', 'date': <String, dynamic>{}},
          'Priority': {
            'type': 'select',
            'select': {
              'options': [
                {'name': 'Высокий'},
              ],
            },
          },
          'Status': {
            'type': 'status',
            'status': {
              'options': [
                {'id': 'a', 'name': 'Backlog'},
                {'id': 'c', 'name': 'Doing'},
                {'id': 'b', 'name': 'Shipped'},
              ],
              'groups': [
                {
                  'name': 'To-do',
                  'option_ids': ['a'],
                },
                {
                  'name': 'In progress',
                  'option_ids': ['c'],
                },
                {
                  'name': 'Complete',
                  'option_ids': ['b'],
                },
              ],
            },
          },
        },
      });
    }
    if (r.method == 'GET') return ok(pages[path.split('/').last]!);
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    final id = r.method == 'POST' ? 'p${pages.length}' : path.split('/').last;
    if (r.method == 'PATCH' && pages[id]?['in_trash'] == true) {
      return http.Response(
        jsonEncode({
          'message': "Can't edit block that is archived. You must unarchive "
              'the block before editing.',
        }),
        400,
      );
    }
    writes.add(r);
    final parent = body['parent'] as Map<String, dynamic>?;
    final page = put(
        id, body['properties'] as Map<String, dynamic>? ?? const {},
        ds: parent?['data_source_id'] as String? ?? 'ds');
    if (body['in_trash'] == true) page['in_trash'] = true;
    return ok(page);
  }
}

Map<String, dynamic> status(String name) => {
      'status': {'name': name},
    };

Map<String, dynamic> title(String s) => {
      'Name': {
        'title': [
          {
            'text': {'content': s},
          },
        ],
      },
    };

void main() {
  late FakeNotion notion;
  late FakeTasks tasks;
  late FakeLinks links;
  late FakeProjects projects;
  late NotionSyncServiceImpl service;

  setUp(() {
    notion = FakeNotion();
    tasks = FakeTasks();
    links = FakeLinks();
    projects = FakeProjects();
    service = NotionSyncServiceImpl(
      gateway: NotionApiGateway(MockClient(notion.handle)),
      links: links,
      tasks: tasks,
      projects: projects,
    );
  });

  Future<NotionSyncResult> sync(
          [Map<String, String> targets = const {'inbox': 'ds'}]) =>
      service.sync(token: 't', targets: targets);
  Task task(String id, {String projectId = 'inbox'}) => Task(
        id: id,
        title: 'Купить хлеб',
        isCompleted: false,
        createdAt: DateTime(2026),
        dueDate: DateTime(2026, 12, 5, 14, 30, 20),
        priority: TaskPriority.high,
        projectId: projectId,
      );

  test('exports once and is idempotent', () async {
    tasks.items['1'] = task('1');
    await sync();
    final result = await sync();
    expect(notion.pages, hasLength(1));
    expect(notion.writes, hasLength(1));
    expect(tasks.items, hasLength(1));
    expect(result.pulled + result.pushed + result.failed, 0);
    expect(notion.writes.single.body, contains('Высокий'));
  });

  test('completion travels both ways', () async {
    tasks.items['1'] = task('1');
    await sync();
    tasks.items['1'] = tasks.items['1']!.copyWith(isCompleted: true);
    await sync();
    expect(jsonEncode(notion.pages['p0']), contains('Shipped'));
    notion.put('p0', {'Status': status('Backlog')});
    await sync();
    expect(tasks.items['1']!.isCompleted, isFalse);
  });

  test('imports remote pages once, skipping finished ones', () async {
    notion.put('x', title('Remote'));
    notion.put('y', {...title('Old'), 'Status': status('Shipped')});
    await sync();
    await sync();
    expect(tasks.items.values.map((t) => t.title), ['Remote']);
    expect(notion.writes, isEmpty);
  });

  test('local delete trashes the page; it is not re-imported', () async {
    tasks.items['1'] = task('1');
    await sync();
    tasks.items.remove('1');
    await service.markTaskDeleted('1');
    await sync();
    await sync();
    expect(notion.pages['p0']!['in_trash'], isTrue);
    expect(tasks.items, isEmpty);
  });

  test('deleting a task already trashed in Notion is not an error', () async {
    tasks.items['1'] = task('1');
    await sync();
    notion.pages['p0']!['in_trash'] = true;
    tasks.items.remove('1');
    await service.markTaskDeleted('1');
    final result = await sync();
    expect(result.failed, 0);
    expect(links.items, isEmpty);
    expect((await sync()).failed, 0);
  });

  test('a task missing without explicit delete never trashes a page', () async {
    tasks.items['1'] = task('1');
    await sync();
    tasks.items.clear();
    await sync();
    expect(notion.pages['p0']!['in_trash'], isFalse);
  });

  test('remote trash keeps the task and does not re-create the page', () async {
    tasks.items['1'] = task('1');
    await sync();
    notion.pages['p0']!['in_trash'] = true;
    await sync();
    await sync();
    expect(tasks.items, contains('1'));
    expect(notion.pages, hasLength(1));
  });

  test('shared project tasks are not exported', () async {
    projects.items = [
      Project(
          id: 's',
          name: 's',
          createdAt: DateTime(2026),
          color: 0,
          isShared: true),
    ];
    tasks.items['1'] = task('1', projectId: 's');
    await sync();
    expect(notion.pages, isEmpty);
  });

  const two = {'work': 'dsF', 'home': 'dsP'};

  test('each project goes to its own database; unmapped ones stay', () async {
    tasks.items['1'] = task('1', projectId: 'work');
    tasks.items['2'] = task('2', projectId: 'home');
    tasks.items['3'] = task('3');
    await sync(two);
    expect(notion.pages.values.map((p) => p['ds']), ['dsF', 'dsP']);
  });

  test('imported pages land in the project of their database', () async {
    notion.put('f', title('F'), ds: 'dsF');
    notion.put('p', title('P'), ds: 'dsP');
    await sync(two);
    expect({for (final t in tasks.items.values) t.title: t.projectId},
        {'F': 'work', 'P': 'home'});
  });

  test('changing project moves the same page once', () async {
    tasks.items['1'] = task('1', projectId: 'work');
    await sync(two);
    tasks.items['1'] = tasks.items['1']!.copyWith(projectId: 'home');
    await sync(two);
    await sync(two);
    expect(notion.pages, hasLength(1));
    expect(notion.pages['p0']!['ds'], 'dsP');
    expect(notion.moves, 1);
    expect(links.items, hasLength(1));
    expect(tasks.items['1']!.dueDate, isNotNull);
  });

  test('moving a page in Notion moves the task', () async {
    tasks.items['1'] = task('1', projectId: 'work');
    await sync(two);
    notion.pages['p0']!['ds'] = 'dsP';
    await sync(two);
    await sync(two);
    expect(tasks.items, hasLength(1));
    expect(tasks.items['1']!.projectId, 'home');
    expect(notion.pages, hasLength(1));
  });

  test('one unavailable database does not block the other', () async {
    tasks.items['1'] = task('1', projectId: 'work');
    tasks.items['2'] = task('2', projectId: 'home');
    notion.broken.add('dsF');
    final result = await sync(two);
    expect(result.failed, 1);
    expect(result.failures.single, startsWith('«dsF»: '));
    expect(notion.pages.values.map((p) => p['ds']), ['dsP']);
  });

  test('replacing a database leaves the old pages in place', () async {
    tasks.items['1'] = task('1', projectId: 'work');
    await sync({'work': 'dsF'});
    await sync({'work': 'dsNew'});
    expect(notion.moves, 0);
    expect(notion.pages.values.map((p) => p['ds']), ['dsF', 'dsNew']);
  });

  test('reassigning a database takes its linked tasks along', () async {
    tasks.items['1'] = task('1');
    await sync({'inbox': 'dsP'});
    tasks.items['2'] = task('2');
    await service.reassignTasks(
        dataSourceId: 'dsP', fromProjectId: 'inbox', toProjectId: 'home');
    await sync({'home': 'dsP'});
    expect(tasks.items['1']!.projectId, 'home');
    expect(tasks.items['2']!.projectId, 'inbox');
    expect(notion.pages, hasLength(1));
  });

  Map<String, dynamic> description(String s) => {
        'Description': {
          'rich_text': [
            {
              'text': {'content': s},
            },
          ],
        },
      };

  test('status travels both ways under its Notion name', () async {
    tasks.items['1'] = task('1');
    await sync();
    notion.put('p0', {'Status': status('Doing')});
    await sync();
    expect(tasks.items['1']!.status, 'Doing');
    tasks.items['1'] = tasks.items['1']!.copyWith(isCompleted: true);
    await sync();
    expect(jsonEncode(notion.pages['p0']), contains('Shipped'));
    tasks.items['1'] =
        tasks.items['1']!.copyWith(isCompleted: false, status: 'Backlog');
    await sync();
    expect(jsonEncode(notion.pages['p0']), contains('Backlog'));
    final writes = notion.writes.length;
    await sync();
    expect(notion.writes, hasLength(writes));
  });

  test('a custom open status is not reset', () async {
    notion.put('x', {...title('A'), 'Status': status('Doing')});
    await sync();
    final t = tasks.items.values.single;
    tasks.items[t.id] = t.copyWith(title: 'B');
    await sync();
    expect(jsonEncode(notion.pages['x']), contains('Doing'));
  });

  test('links from an older version do not erase new Notion fields', () async {
    notion.put('x', {
      ...title('A'),
      ...description('Keep me'),
      'Status': status('Doing'),
      'Assignee': {
        'people': [
          {'id': 'u2'},
        ],
      },
    });
    tasks.items['1'] = task('1').copyWith(
        title: 'A', lastModified: DateTime(2040), priority: TaskPriority.none);
    await links.save(NotionLink(
      taskId: '1',
      pageId: 'x',
      dataSourceId: 'ds',
      base: const {'title': 'A', 'done': '0', 'priority': 'none'},
      remoteEditedAt: DateTime.utc(2029),
    ));
    await sync();
    final page = jsonEncode(notion.pages['x']);
    expect(page, allOf(contains('Keep me'), contains('Doing'), contains('u2')));
    expect(tasks.items['1']!.description, 'Keep me');
    expect(tasks.items['1']!.assigneeIds, ['u2']);
  });

  test('long descriptions are split and can be cleared', () async {
    final text = 'я' * 4500;
    tasks.items['1'] = task('1').copyWith(description: text);
    await sync();
    expect('"content"'.allMatches(notion.writes.single.body), hasLength(4));
    tasks.items['1'] = tasks.items['1']!.copyWith(description: '');
    await sync();
    expect(jsonEncode(notion.pages['p0']), isNot(contains('яя')));
  });

  test('new tasks are assigned to the database creator', () async {
    tasks.items['1'] = task('1');
    tasks.items['2'] = task('2').copyWith(assigneeIds: <String>[]);
    final result = await sync();
    expect(tasks.items['1']!.assigneeIds, ['u1']);
    expect(tasks.items['2']!.assigneeIds, isEmpty);
    expect(result.trackers['inbox']!.people, {'u1': 'Owner'});
  });

  test('an unassignable owner does not block the task', () async {
    notion.assignable = false;
    tasks.items['1'] = task('1');
    expect((await sync()).failed, 0);
    expect(notion.pages, hasLength(1));
  });

  test('subtasks sync with to-dos and leave other blocks alone', () async {
    tasks.items['1'] = task('1').copyWith(subtasks: const [
      Subtask(id: 'a', title: 'one'),
      Subtask(id: 'b', title: 'two'),
    ]);
    await sync();
    expect(notion.todos('p0'), {'one': false, 'two': false});
    notion.blocks['p0']!.insert(0, {'id': 'text', 'type': 'paragraph'});

    tasks.items['1'] = tasks.items['1']!.copyWith(subtasks: const [
      Subtask(id: 'a', title: 'one', isCompleted: true),
    ]);
    notion.addTodo('p0', 'three');
    await sync();
    expect(notion.todos('p0'), {'one': true, 'three': false});
    expect(notion.blocks['p0']!.first['id'], 'text');
    expect(tasks.items['1']!.subtasks.map((s) => s.title), ['one', 'three']);
    await sync();
    expect(notion.blocks['p0'], hasLength(3));

    notion.blocks['p0']!.removeWhere((b) => b['type'] == 'to_do');
    notion.put('p0', const {});
    await sync();
    expect(tasks.items['1']!.subtasks, isEmpty);
  });

  test('relinking hands the page to the finished instance', () async {
    tasks.items['1'] = task('1');
    await sync();
    tasks.items['old'] = task('old');
    await service.relinkTask('1', 'old');
    await sync();
    expect(notion.pages, hasLength(2));
    expect(links.items, hasLength(2));
  });

  test('edits to different fields merge; conflicts follow the flag', () {
    final r = mergeSnapshots(
      base: {'title': 'a', 'done': '0', 'due': null},
      local: {'title': 'b', 'done': '0', 'due': 'L'},
      remote: {'title': 'a', 'done': '1', 'due': 'R'},
      remoteWinsConflicts: true,
    );
    expect(r.toPush, {'title': 'b'});
    expect(r.toPull, {'done': '1', 'due': 'R'});
  });
}
