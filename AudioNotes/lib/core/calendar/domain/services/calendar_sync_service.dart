import '../../../../features/tasks/domain/entities/task.dart';
import '../entities/sync_queue_entry.dart';

abstract class CalendarSyncService {
  bool get isSyncEnabled;
  Future<void> enqueueTask(Task task, SyncOperation operation);
  Future<void> processQueue();
  Future<void> triggerFullSync();
}
