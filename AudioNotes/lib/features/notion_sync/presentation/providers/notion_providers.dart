import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../tasks/presentation/providers/providers.dart';
import '../../../tasks/presentation/state/tasks_state.dart';
import '../../data/datasources/notion_link_datasource.dart';
import '../../data/services/notion_api_gateway.dart';
import '../../data/services/notion_sync_service_impl.dart';
import '../../domain/entities/tracker_info.dart';
import '../../domain/services/notion_sync_service.dart';
import '../notifiers/notion_sync_notifier.dart';
import '../state/notion_sync_state.dart';

final notionSyncServiceProvider = Provider<NotionSyncService>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return NotionSyncServiceImpl(
    gateway: NotionApiGateway(client),
    links: NotionLinkDatasource(),
    tasks: ref.watch(taskRepositoryProvider),
    projects: ref.watch(projectRepositoryProvider),
  );
});

final StateNotifierProvider<NotionSyncNotifier, NotionSyncState>
    notionSyncProvider =
    StateNotifierProvider<NotionSyncNotifier, NotionSyncState>((ref) {
  final notifier = NotionSyncNotifier(
    service: ref.watch(notionSyncServiceProvider),
    secureStorage: ref.watch(secureStorageProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    reloadTasks: () => ref.read(tasksProvider.notifier).loadTasks(),
  );
  ref.listen<TasksState>(tasksProvider, (prev, next) {
    if (prev != null && !identical(prev.tasks, next.tasks)) {
      notifier.onTasksChanged();
    }
  });
  return notifier;
});

/// Statuses, priorities and people to offer for tasks of a project.
final ProviderFamily<TrackerInfo, String> trackerInfoProvider =
    Provider.family<TrackerInfo, String>((ref, id) {
  final state = ref.watch(notionSyncProvider);
  if (!state.isConnected || !state.databases.containsKey(id)) {
    return TrackerInfo.local;
  }
  return state.trackers[id] ?? TrackerInfo.local;
});
