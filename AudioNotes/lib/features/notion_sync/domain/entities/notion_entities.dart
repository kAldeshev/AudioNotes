import 'tracker_info.dart';

/// Canonical field values shared by a task and its Notion page. A missing key
/// means the field is not mapped (or not representable) and must be ignored.
typedef SyncSnapshot = Map<String, String?>;

abstract class SyncField {
  static const title = 'title';
  static const done = 'done';
  static const due = 'due';
  static const priority = 'priority';
  static const status = 'status';
  static const description = 'description';
  static const assignee = 'assignee';

  // Bookkeeping kept next to the base snapshot, never merged as fields.
  static const checklist = '_checklist';
  static const checkedAt = '_checkedAt';
}

class NotionDataSource {
  const NotionDataSource({required this.id, required this.title});

  final String id;
  final String title;

  // Identity is the id: titles can change in Notion at any time.
  @override
  bool operator ==(Object other) => other is NotionDataSource && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class NotionPage {
  const NotionPage({
    required this.id,
    required this.lastEdited,
    required this.inTrash,
    required this.snapshot,
    this.isDone = false,
  });

  final String id;
  final DateTime lastEdited;
  final bool inTrash;
  final SyncSnapshot snapshot;
  final bool isDone;
}

class NotionTodo {
  const NotionTodo(this.id, this.title, {this.done = false});

  final String id;
  final String title;
  final bool done;
}

/// Pairs a subtask with a to-do block, with the last agreed values.
class ChecklistLink {
  const ChecklistLink(this.subtaskId, this.blockId, this.title, this.done);

  factory ChecklistLink.fromJson(Map<String, dynamic> j) => ChecklistLink(
        j['s'] as String,
        j['b'] as String,
        j['t'] as String,
        j['d'] as bool,
      );

  final String subtaskId;
  final String blockId;
  final String title;
  final bool done;

  Map<String, dynamic> toJson() =>
      {'s': subtaskId, 'b': blockId, 't': title, 'd': done};
}

/// Connects a task to a page. [base] is the last state both sides agreed on.
class NotionLink {
  const NotionLink({
    required this.taskId,
    required this.pageId,
    required this.dataSourceId,
    required this.base,
    required this.remoteEditedAt,
    this.pendingDelete = false,
    this.detached = false,
  });

  final String taskId;
  final String pageId;
  final String dataSourceId;
  final SyncSnapshot base;
  final DateTime remoteEditedAt;

  /// The task was deleted in the app; the page still has to be trashed.
  final bool pendingDelete;

  /// The page was trashed in Notion; the task is kept but not re-created.
  final bool detached;

  NotionLink copyWith({
    String? dataSourceId,
    SyncSnapshot? base,
    DateTime? remoteEditedAt,
    bool? detached,
  }) =>
      NotionLink(
        taskId: taskId,
        pageId: pageId,
        dataSourceId: dataSourceId ?? this.dataSourceId,
        base: base ?? this.base,
        remoteEditedAt: remoteEditedAt ?? this.remoteEditedAt,
        pendingDelete: pendingDelete,
        detached: detached ?? this.detached,
      );
}

class NotionSyncResult {
  const NotionSyncResult({
    this.pushed = 0,
    this.pulled = 0,
    this.failed = 0,
    this.failures = const [],
    this.trackers = const {},
  });

  final int pushed;
  final int pulled;
  final int failed;

  /// What went wrong, as "«task»: reason", for the first few failures.
  final List<String> failures;

  /// By project id.
  final Map<String, TrackerInfo> trackers;
}

class NotionException implements Exception {
  const NotionException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  /// The page or block is already in Notion's trash, so it cannot be edited.
  bool get isArchived =>
      statusCode == 400 && message.toLowerCase().contains('archived');

  @override
  String toString() => message;
}
