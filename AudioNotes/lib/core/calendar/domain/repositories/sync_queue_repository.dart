import '../entities/sync_queue_entry.dart';

abstract class SyncQueueRepository {
  Future<void> enqueue(SyncQueueEntry entry);
  Future<List<SyncQueueEntry>> getPendingEntries();
  Future<void> delete(String id);
  Future<void> incrementRetry(String id);
}
