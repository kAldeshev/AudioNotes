import '../../../tasks/domain/entities/priority.dart';
import '../../../tasks/domain/entities/task.dart';
import '../entities/notion_entities.dart';
import '../entities/tracker_info.dart';

const _maxDescriptionLength = 50000;
const _maxTitleLength = 2000; // Notion's rich text limit

/// Midnight means "date only"; other times use UTC with minute precision,
/// which is the most Notion stores.
String encodeDue(DateTime value) {
  final local = value.toLocal();
  if (local.hour == 0 && local.minute == 0) {
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
  final utc = value.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day, utc.hour, utc.minute)
      .toIso8601String();
}

String normalizeTitle(String title) {
  final trimmed = title.trim();
  return trimmed.length <= _maxTitleLength
      ? trimmed
      : trimmed.substring(0, _maxTitleLength).trim();
}

String normalizeDescription(String text) {
  final trimmed = text.trim();
  return trimmed.length <= _maxDescriptionLength
      ? trimmed
      : trimmed.substring(0, _maxDescriptionLength).trim();
}

String encodeAssignees(Iterable<String> ids) =>
    (ids.toList()..sort()).join(',');

/// [knownStatus] stands in for a status the app has not stored yet.
SyncSnapshot snapshotOf(Task task, TrackerInfo info, {String? knownStatus}) => {
      SyncField.title: normalizeTitle(task.title),
      SyncField.done: task.isCompleted ? '1' : '0',
      SyncField.due: task.dueDate == null ? null : encodeDue(task.dueDate!),
      SyncField.priority: task.priority.name,
      SyncField.description: normalizeDescription(task.description),
      if (info.statuses.isNotEmpty)
        SyncField.status: info.effectiveStatus(
          task.status,
          isCompleted: task.isCompleted,
          fallback: knownStatus,
        ),
      if (task.assigneeIds != null)
        SyncField.assignee: encodeAssignees(task.assigneeIds!),
    };

Task applySnapshot(
  Task task,
  SyncSnapshot changes,
  DateTime now,
  TrackerInfo info,
) {
  var result = task.copyWith(lastModified: now);
  if (changes.containsKey(SyncField.title)) {
    result = result.copyWith(title: changes[SyncField.title]);
  }
  void setDone(bool done) {
    if (done == result.isCompleted) return;
    result = result.copyWith(
      isCompleted: done,
      completedAt: done ? now : null,
    );
  }

  if (changes.containsKey(SyncField.done)) {
    setDone(changes[SyncField.done] == '1');
  }
  if (changes.containsKey(SyncField.status)) {
    final status = changes[SyncField.status];
    setDone(info.isDone(status));
    result = result.copyWith(status: status);
  }
  if (changes.containsKey(SyncField.description)) {
    result = result.copyWith(description: changes[SyncField.description] ?? '');
  }
  if (changes.containsKey(SyncField.assignee)) {
    result = result.copyWith(
      assigneeIds: (changes[SyncField.assignee] ?? '')
          .split(',')
          .where((id) => id.isNotEmpty)
          .toList(),
    );
  }
  if (changes.containsKey(SyncField.due)) {
    final due = changes[SyncField.due];
    result = result.copyWith(
      dueDate: due == null ? null : DateTime.parse(due).toLocal(),
    );
  }
  if (changes.containsKey(SyncField.priority)) {
    result = result.copyWith(
      priority: TaskPriority.values.asNameMap()[changes[SyncField.priority]] ??
          TaskPriority.none,
    );
  }
  return result;
}
