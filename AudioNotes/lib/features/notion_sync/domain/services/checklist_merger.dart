import '../../../tasks/domain/entities/subtask.dart';
import '../entities/notion_entities.dart';

class ChecklistPlan {
  final List<Subtask> local = [];
  final List<ChecklistLink> links = [];
  final List<Subtask> toCreate = [];
  final List<({String blockId, String? title, bool? done})> toUpdate = [];
  final List<String> toDelete = [];
}

/// Three-way merge of subtasks and the to-do blocks of a page. If both sides
/// changed the same thing the app wins; an edit always beats a deletion.
ChecklistPlan mergeChecklist({
  required List<ChecklistLink> base,
  required List<Subtask> local,
  required List<NotionTodo> remote,
  required String Function() newId,
}) {
  final plan = ChecklistPlan();
  final linkOf = {for (final b in base) b.subtaskId: b};
  final todos = {for (final t in remote) t.id: t};
  final linkedBlocks = base.map((b) => b.blockId).toSet();
  final unlinked = remote.where((t) => !linkedBlocks.contains(t.id)).toList();
  final localIds = local.map((s) => s.id).toSet();

  void keep(Subtask s, String blockId) {
    plan.local.add(s);
    plan.links.add(ChecklistLink(s.id, blockId, s.title, s.isCompleted));
  }

  for (final s in local) {
    final b = linkOf[s.id];
    if (b == null) {
      // Same title on both sides: pair them instead of duplicating.
      final i = unlinked.indexWhere((t) => t.title == s.title.trim());
      if (i < 0) {
        plan.local.add(s);
        plan.toCreate.add(s);
      } else {
        final t = unlinked.removeAt(i);
        keep(s.copyWith(isCompleted: s.isCompleted || t.done), t.id);
        if (s.isCompleted && !t.done) {
          plan.toUpdate.add((blockId: t.id, title: null, done: true));
        }
      }
      continue;
    }
    final t = todos[b.blockId];
    final titleChanged = s.title != b.title;
    final doneChanged = s.isCompleted != b.done;
    if (t == null) {
      if (titleChanged || doneChanged) {
        plan.local.add(s);
        plan.toCreate.add(s);
      }
      continue;
    }
    final title = titleChanged || t.title.isEmpty ? s.title : t.title;
    final done = doneChanged ? s.isCompleted : t.done;
    if (title != t.title || done != t.done) {
      plan.toUpdate.add((
        blockId: t.id,
        title: title != t.title ? title : null,
        done: done != t.done ? done : null,
      ));
    }
    keep(s.copyWith(title: title, isCompleted: done), t.id);
  }

  for (final b in base.where((b) => !localIds.contains(b.subtaskId))) {
    final t = todos[b.blockId];
    if (t == null) continue;
    if (t.title == b.title && t.done == b.done) {
      plan.toDelete.add(t.id);
    } else {
      keep(Subtask(id: b.subtaskId, title: t.title, isCompleted: t.done), t.id);
    }
  }

  for (final t in unlinked.where((t) => t.title.isNotEmpty)) {
    keep(Subtask(id: newId(), title: t.title, isCompleted: t.done), t.id);
  }
  return plan;
}
