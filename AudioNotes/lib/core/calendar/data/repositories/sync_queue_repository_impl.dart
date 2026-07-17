import '../../domain/entities/sync_queue_entry.dart';
import '../../domain/repositories/sync_queue_repository.dart';
import '../datasources/sync_queue_local_datasource.dart';

class SyncQueueRepositoryImpl implements SyncQueueRepository {
  final SyncQueueLocalDatasource _datasource;

  SyncQueueRepositoryImpl(this._datasource);

  @override
  Future<void> enqueue(SyncQueueEntry entry) => _datasource.insert(entry);

  @override
  Future<List<SyncQueueEntry>> getPendingEntries() => _datasource.getPending();

  @override
  Future<void> delete(String id) => _datasource.delete(id);

  @override
  Future<void> incrementRetry(String id) => _datasource.incrementRetry(id);
}
