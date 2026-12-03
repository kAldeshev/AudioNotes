import '../entities/notion_entities.dart';
import '../entities/tracker_info.dart';

abstract class NotionLinkRepository {
  Future<List<NotionLink>> getLinks();
  Future<void> save(NotionLink link);

  /// The page of [taskId] now belongs to [newTaskId].
  Future<void> relink(String taskId, String newTaskId);
  Future<void> markDeleted(String taskId);
  Future<void> delete(String taskId, String dataSourceId);
}

abstract class NotionGateway {
  Future<List<NotionDataSource>> listDataSources(String token);
  Future<NotionTracker> openTracker(String token, String dataSourceId);
}

/// One Notion database whose columns have been mapped to task fields.
abstract class NotionTracker {
  TrackerInfo get info;
  Future<List<NotionTodo>> fetchTodos(String pageId);

  /// Returns the ids of the new blocks in the same order.
  Future<List<String>> appendTodos(String pageId, List<NotionTodo> todos);
  Future<void> updateTodo(String blockId, {String? title, bool? done});
  Future<void> deleteTodo(String blockId);
  Future<List<NotionPage>> fetchPages();

  /// Null when the page is gone or no longer shared with the integration.
  Future<NotionPage?> fetchPage(String pageId);
  Future<NotionPage> createPage(SyncSnapshot snapshot);
  Future<NotionPage> updatePage(String pageId, SyncSnapshot changes);

  /// Moves an existing page into this database, keeping its content.
  Future<void> movePageHere(String pageId);
  Future<void> trashPage(String pageId);
}
