import '../../../../features/tasks/domain/entities/task.dart';
import '../entities/sync_queue_entry.dart';

abstract class CalendarSyncService {
  bool get isSyncEnabled;

  /// Why the latest sync failed, or null if it succeeded.
  String? get lastError;

  Future<void> enqueueTask(Task task, SyncOperation operation);
  Future<void> processQueue();
  Future<void> triggerFullSync();
}
