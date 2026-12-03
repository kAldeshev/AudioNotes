import '../entities/notion_entities.dart';

abstract class NotionSyncService {
  Future<List<NotionDataSource>> listDataSources(String token);

  /// [targets] maps project ids to data source ids, one to one. A [full]
  /// sync also re-reads the checklists of pages that look unchanged.
  Future<NotionSyncResult> sync({
    required String token,
    required Map<String, String> targets,
    bool full = false,
  });

  /// Moves tasks already linked to [dataSourceId] from [fromProjectId].
  Future<void> reassignTasks({
    required String dataSourceId,
    required String fromProjectId,
    required String toProjectId,
  });

  /// Runs [action] while no sync is in progress.
  Future<T> exclusive<T>(Future<T> Function() action);

  /// The page of [taskId] now belongs to [newTaskId].
  Future<void> relinkTask(String taskId, String newTaskId);
  Future<void> markTaskDeleted(String taskId);
}
