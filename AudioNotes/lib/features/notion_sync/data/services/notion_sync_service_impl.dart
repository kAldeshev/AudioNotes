import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../tasks/domain/entities/task.dart';
import '../../../tasks/domain/repositories/project_repository.dart';
import '../../../tasks/domain/repositories/task_repository.dart';
import '../../domain/entities/notion_entities.dart';
import '../../domain/entities/tracker_info.dart';
import '../../domain/repositories/notion_repositories.dart';
import '../../domain/services/checklist_merger.dart';
import '../../domain/services/notion_sync_service.dart';
import '../../domain/services/snapshot_merger.dart';
import '../../domain/services/task_snapshot.dart';

class _Target {
  _Target(this.projectId, this.dataSourceId, this.tracker, this.pages);

  final String projectId;
  final String dataSourceId;
  final NotionTracker tracker;
  final Map<String, NotionPage> pages;
}

/// State-based sync: compares both sides with the last agreed state instead of
/// replaying a queue, so missed or failed runs recover by themselves.
class NotionSyncServiceImpl implements NotionSyncService {
  NotionSyncServiceImpl({
    required NotionGateway gateway,
    required NotionLinkRepository links,
    required TaskRepository tasks,
    required ProjectRepository projects,
  })  : _gateway = gateway,
        _links = links,
        _tasks = tasks,
        _projects = projects;

  final NotionGateway _gateway;
  final NotionLinkRepository _links;
  final TaskRepository _tasks;
  final ProjectRepository _projects;
  final _uuid = const Uuid();
  Future<void> _queue = Future.value();

  @override
  Future<T> exclusive<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<void> relinkTask(String taskId, String newTaskId) =>
      _links.relink(taskId, newTaskId);

  @override
  Future<List<NotionDataSource>> listDataSources(String token) =>
      _gateway.listDataSources(token);

  @override
  Future<void> markTaskDeleted(String taskId) => _links.markDeleted(taskId);

  @override
  Future<void> reassignTasks({
    required String dataSourceId,
    required String fromProjectId,
    required String toProjectId,
  }) async {
    final tasks = await _tasks.getTasks();
    final linked = (await _links.getLinks())
        .where((l) => l.dataSourceId == dataSourceId)
        .map((l) => l.taskId)
        .toSet();
    for (final task in tasks) {
      if (task.projectId == fromProjectId && linked.contains(task.id)) {
        await _tasks.updateTask(task.copyWith(projectId: toProjectId));
      }
    }
  }

  @override
  Future<NotionSyncResult> sync({
    required String token,
    required Map<String, String> targets,
    bool full = false,
  }) =>
      exclusive(() => _sync(token, targets, full));

  Future<NotionSyncResult> _sync(
    String token,
    Map<String, String> targets,
    bool full,
  ) async {
    await _tasks.getTasks(); // runs the migrations before links are read
    final syncable = (await _projects.getProjects())
        .where((p) => !p.isShared)
        .map((p) => p.id)
        .toSet();
    final mapped = {
      for (final e in targets.entries)
        if (syncable.contains(e.key)) e.key: e.value,
    };

    var pushed = 0;
    var pulled = 0;
    var failed = 0;
    final failures = <String>[];

    // One bad item must not block the rest; connection and auth errors must.
    Future<void> guard(
      String item,
      Future<void> Function() action,
    ) async {
      try {
        await action();
      } on NotionException catch (e) {
        if (e.statusCode == null || {401, 429}.contains(e.statusCode)) {
          rethrow;
        }
        failed++;
        if (failures.length < 5) failures.add('«$item»: ${e.message}');
      }
    }

    final byProject = <String, _Target>{};
    for (final e in mapped.entries) {
      await guard(e.value, () async {
        final tracker = await _gateway.openTracker(token, e.value);
        final pages = {for (final p in await tracker.fetchPages()) p.id: p};
        byProject[e.key] = _Target(e.key, e.value, tracker, pages);
      });
    }
    final bySource = {for (final t in byProject.values) t.dataSourceId: t};
    final mappedSources = mapped.values.toSet();

    final allLinks = await _links.getLinks();
    final links =
        allLinks.where((l) => mappedSources.contains(l.dataSourceId)).toList();
    final linkedTasks = links.map((l) => l.taskId).toSet();
    final linkedPages = allLinks.map((l) => l.pageId).toSet();
    final tasks = {for (final t in await _tasks.getTasks()) t.id: t};

    for (final link in links) {
      final source = bySource[link.dataSourceId];
      if (source == null) continue; // database unavailable in this run
      await guard(tasks[link.taskId]?.title ?? link.pageId, () async {
        if (link.pendingDelete) {
          await source.tracker.trashPage(link.pageId);
          await _links.delete(link.taskId, link.dataSourceId);
          pushed++;
          return;
        }
        final task = tasks[link.taskId];
        if (task == null) return;

        if (task.projectId != source.projectId) {
          final destination = byProject[task.projectId];
          if (destination == null || link.detached) return;
          if (await _moveRemote(task, link, links, destination)) pushed++;
          return;
        }

        // The page was dragged to another mapped database in Notion.
        final movedTo = byProject.values
            .where((t) => t != source && t.pages.containsKey(link.pageId))
            .firstOrNull;
        if (movedTo != null && !source.pages.containsKey(link.pageId)) {
          if (await _moveLocal(link, source, movedTo)) pulled++;
          return;
        }

        final result = await _merge(task, link, source, full);
        if (result.pushed) pushed++;
        if (result.pulled) pulled++;
      });
    }

    for (final task in tasks.values) {
      final target = byProject[task.projectId];
      if (target == null ||
          linkedTasks.contains(task.id) ||
          task.isOccurrence ||
          task.isCompleted) {
        continue;
      }
      await guard(task.title, () async {
        final page = await _create(target.tracker, task);
        final link = NotionLink(
          taskId: task.id,
          pageId: page.id,
          dataSourceId: target.dataSourceId,
          base: page.snapshot,
          remoteEditedAt: page.lastEdited,
        );
        await _links.save(link);
        pushed++;
        await _markIfDeletedMeanwhile(task.id);
        if (await _pullAssignee(task, page, target.tracker.info)) pulled++;
        if (task.subtasks.isNotEmpty) {
          await _syncChecklist(task, link, target.tracker);
        }
      });
    }

    for (final target in byProject.values) {
      for (final page in target.pages.values) {
        final title = page.snapshot[SyncField.title];
        if (linkedPages.contains(page.id) ||
            page.inTrash ||
            title == null ||
            page.isDone) {
          continue;
        }
        final now = DateTime.now();
        final task = applySnapshot(
          Task(
            id: _uuid.v4(),
            title: title,
            isCompleted: false,
            createdAt: now,
            projectId: target.projectId,
          ),
          page.snapshot,
          now,
          target.tracker.info,
        );
        // Link first: an orphan link is harmless, an unlinked task would be
        // exported back to Notion as a duplicate.
        final link = NotionLink(
          taskId: task.id,
          pageId: page.id,
          dataSourceId: target.dataSourceId,
          base: page.snapshot,
          remoteEditedAt: page.lastEdited,
        );
        await _links.save(link);
        await _tasks.addTask(task);
        pulled++;
        await guard(
          task.title,
          () => _syncChecklist(task, link, target.tracker),
        );
      }
    }

    return NotionSyncResult(
      pushed: pushed,
      pulled: pulled,
      failed: failed,
      failures: failures,
      trackers: {for (final t in byProject.values) t.projectId: t.tracker.info},
    );
  }

  /// The task changed project in the app: its page follows.
  Future<bool> _moveRemote(
    Task task,
    NotionLink link,
    List<NotionLink> links,
    _Target destination,
  ) async {
    final existing = links
        .where((l) =>
            l.taskId == task.id && l.dataSourceId == destination.dataSourceId)
        .firstOrNull;
    if (existing != null) {
      // Same page: an earlier move was interrupted before the cleanup.
      if (existing.pageId == link.pageId) {
        await _links.delete(link.taskId, link.dataSourceId);
      }
      return false;
    }

    final tracker = destination.tracker;
    await tracker.movePageHere(link.pageId);
    var page = await tracker.fetchPage(link.pageId);
    if (page == null) throw const NotionException('Moved', statusCode: 404);
    // Columns may differ between databases, so the task restores the values.
    final changes = mergeSnapshots(
      base: const {},
      local: snapshotOf(task, tracker.info),
      remote: page.snapshot,
      remoteWinsConflicts: false,
    ).toPush;
    if (changes.isNotEmpty) page = await tracker.updatePage(page.id, changes);
    await _links.save(NotionLink(
      taskId: task.id,
      pageId: link.pageId,
      dataSourceId: destination.dataSourceId,
      base: {...page.snapshot, ..._bookkeeping(link)},
      remoteEditedAt: page.lastEdited,
    ));
    await _links.delete(link.taskId, link.dataSourceId);
    await _markIfDeletedMeanwhile(task.id);
    return true;
  }

  Future<bool> _moveLocal(
    NotionLink link,
    _Target from,
    _Target to,
  ) async {
    final current = await _find(link.taskId);
    if (current == null || current.projectId != from.projectId) return false;
    // Columns absent from the new database must not clear local values.
    final page = to.pages[link.pageId]!;
    final local = snapshotOf(current, to.tracker.info);
    await _links.save(link.copyWith(
      dataSourceId: to.dataSourceId,
      base: {
        for (final k in page.snapshot.keys) k: page.snapshot[k] ?? local[k],
        ..._bookkeeping(link),
      },
      remoteEditedAt: page.lastEdited,
      detached: false,
    ));
    await _tasks.updateTask(current.copyWith(projectId: to.projectId));
    await _links.delete(link.taskId, link.dataSourceId);
    await _markIfDeletedMeanwhile(link.taskId);
    return true;
  }

  Future<({bool pushed, bool pulled})> _merge(
    Task task,
    NotionLink link,
    _Target target,
    bool full,
  ) async {
    const unchanged = (pushed: false, pulled: false);
    var page = target.pages[link.pageId];
    if (page == null) {
      if (link.detached) return unchanged;
      // Query results can lag, so confirm before treating it as removed.
      page = await target.tracker.fetchPage(link.pageId);
    }
    if (page == null || page.inTrash) {
      await _links.save(link.copyWith(detached: true));
      return unchanged;
    }
    // Stale result: older than what this app last saw.
    if (page.lastEdited.isBefore(link.remoteEditedAt)) return unchanged;

    final info = target.tracker.info;
    final knownStatus =
        link.base[SyncField.status] ?? page.snapshot[SyncField.status];
    final local = snapshotOf(task, info, knownStatus: knownStatus);
    final merge = mergeSnapshots(
      base: link.base,
      local: local,
      remote: page.snapshot,
      remoteWinsConflicts: page.lastEdited.isAfter(task.lastModified),
    );

    var editedAt = page.lastEdited;
    if (merge.toPush.isNotEmpty) {
      final NotionPage updated;
      try {
        updated = await target.tracker.updatePage(link.pageId, merge.toPush);
      } on NotionException catch (e) {
        if (!e.isArchived) rethrow;
        // Trashed in Notion after the list was read: same as removed.
        await _links.save(link.copyWith(detached: true));
        return unchanged;
      }
      editedAt = updated.lastEdited;
    }
    final base = {...merge.merged};
    var pulled = false;
    if (merge.toPull.isNotEmpty) {
      pulled = await _pull(task.id, local, merge.toPull, info, knownStatus);
      if (!pulled) {
        // Edited meanwhile: keep the old base so the next run re-merges.
        for (final key in merge.toPull.keys) {
          base.remove(key);
          if (link.base.containsKey(key)) base[key] = link.base[key];
        }
      }
    }
    final saved = link.copyWith(
      base: base,
      remoteEditedAt: editedAt,
      detached: false,
    );
    await _links.save(saved);

    if (_needsChecklistSync(task, saved, page, full)) {
      final list = await _syncChecklist(task, saved, target.tracker);
      return (
        pushed: merge.toPush.isNotEmpty || list.pushed,
        pulled: pulled || list.pulled,
      );
    }
    return (pushed: merge.toPush.isNotEmpty, pulled: pulled);
  }

  /// New pages are assigned to the database owner unless the user chose.
  Future<NotionPage> _create(NotionTracker tracker, Task task) async {
    final snapshot = snapshotOf(task, tracker.info);
    final owner = tracker.info.ownerId;
    if (task.assigneeIds != null || owner == null) {
      return tracker.createPage(snapshot);
    }
    try {
      return await tracker.createPage({...snapshot, SyncField.assignee: owner});
    } on NotionException catch (e) {
      if (!{400, 403, 404}.contains(e.statusCode)) rethrow;
      return tracker.createPage(snapshot); // the owner cannot be assigned
    }
  }

  Future<bool> _pullAssignee(
    Task task,
    NotionPage page,
    TrackerInfo info,
  ) async {
    final assignee = page.snapshot[SyncField.assignee];
    if (task.assigneeIds != null || assignee == null) return false;
    final current = await _find(task.id);
    if (current == null || current.assigneeIds != null) return false;
    await _tasks.updateTask(applySnapshot(
      current,
      {SyncField.assignee: assignee},
      DateTime.now(),
      info,
    ));
    return true;
  }

  SyncSnapshot _bookkeeping(NotionLink link) => {
        for (final key in [SyncField.checklist, SyncField.checkedAt])
          if (link.base.containsKey(key)) key: link.base[key],
      };

  List<ChecklistLink> _checklistOf(NotionLink link) {
    final json = link.base[SyncField.checklist];
    if (json == null) return const [];
    return (jsonDecode(json) as List<dynamic>)
        .map((j) => ChecklistLink.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  /// Reading blocks costs a request per page, so only when something changed.
  bool _needsChecklistSync(
    Task task,
    NotionLink link,
    NotionPage page,
    bool full,
  ) {
    final base = {for (final b in _checklistOf(link)) b.subtaskId: b};
    if (task.subtasks.length != base.length ||
        task.subtasks.any((s) =>
            base[s.id]?.title != s.title ||
            base[s.id]?.done != s.isCompleted)) {
      return true;
    }
    final checked = DateTime.tryParse(link.base[SyncField.checkedAt] ?? '');
    if (checked == null) return !task.isCompleted;
    if (full && !task.isCompleted) return true;
    // Notion rounds edit times down to the minute.
    return page.lastEdited.add(const Duration(minutes: 2)).isAfter(checked);
  }

  Future<({bool pushed, bool pulled})> _syncChecklist(
    Task task,
    NotionLink link,
    NotionTracker tracker,
  ) async {
    final checkedAt = DateTime.now().toUtc();
    final plan = mergeChecklist(
      base: _checklistOf(link),
      local: task.subtasks,
      remote: await tracker.fetchTodos(link.pageId),
      newId: _uuid.v4,
    );
    for (final u in plan.toUpdate) {
      await tracker.updateTodo(u.blockId, title: u.title, done: u.done);
    }
    for (final id in plan.toDelete) {
      await tracker.deleteTodo(id);
    }
    if (plan.toCreate.isNotEmpty) {
      final ids = await tracker.appendTodos(link.pageId, [
        for (final s in plan.toCreate)
          NotionTodo('', normalizeTitle(s.title), done: s.isCompleted),
      ]);
      for (var i = 0; i < ids.length && i < plan.toCreate.length; i++) {
        final s = plan.toCreate[i];
        plan.links.add(ChecklistLink(s.id, ids[i], s.title, s.isCompleted));
      }
    }

    // Saved against what was merged: if the task is edited meanwhile, the
    // next run sees the difference as a local change.
    var pulled = false;
    if (!_same(plan.local, task.subtasks)) {
      final current = await _find(task.id);
      if (current == null || !_same(current.subtasks, task.subtasks)) {
        return (pushed: true, pulled: false);
      }
      await _tasks.updateTask(current.copyWith(subtasks: plan.local));
      pulled = true;
    }
    await _links.save(link.copyWith(base: {
      ...link.base,
      SyncField.checklist: jsonEncode(plan.links),
      SyncField.checkedAt: checkedAt.toIso8601String(),
    }));
    return (
      pushed: plan.toCreate.isNotEmpty ||
          plan.toUpdate.isNotEmpty ||
          plan.toDelete.isNotEmpty,
      pulled: pulled,
    );
  }

  bool _same(List<Object> a, List<Object> b) =>
      a.length == b.length &&
      List.generate(a.length, (i) => a[i] == b[i]).every((same) => same);

  /// Re-reads the task so edits made during the network calls are not lost.
  Future<bool> _pull(
    String taskId,
    SyncSnapshot expected,
    SyncSnapshot changes,
    TrackerInfo info,
    String? knownStatus,
  ) async {
    final current = await _find(taskId);
    if (current == null) return false;
    final actual = snapshotOf(current, info, knownStatus: knownStatus);
    if (changes.keys.any((k) => actual[k] != expected[k])) return false;
    await _tasks
        .updateTask(applySnapshot(current, changes, DateTime.now(), info));
    return true;
  }

  Future<Task?> _find(String id) async =>
      (await _tasks.getTasks()).where((t) => t.id == id).firstOrNull;

  /// A task deleted while its link was being written is cleaned up next run.
  Future<void> _markIfDeletedMeanwhile(String taskId) async {
    if (await _find(taskId) == null) await _links.markDeleted(taskId);
  }
}
