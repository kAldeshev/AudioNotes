import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/data/services/google_auth_service.dart';
import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/calendar/data/datasources/sync_queue_local_datasource.dart';
import '../../../../core/calendar/data/repositories/sync_queue_repository_impl.dart';
import '../../../../core/calendar/data/services/calendar_sync_service_impl.dart';
import '../../../../core/calendar/data/services/google_calendar_api_service.dart';
import '../../../../core/calendar/domain/repositories/sync_queue_repository.dart';
import '../../../../core/calendar/domain/services/calendar_sync_service.dart';
import '../../../../core/calendar/presentation/notifiers/calendar_settings_notifier.dart';
import '../../../../core/calendar/presentation/state/calendar_settings_state.dart';
import '../../../../features/tasks/presentation/providers/providers.dart';

final googleAuthServiceInstanceProvider = Provider<GoogleAuthService>((ref) {
  return ref.watch(authServiceProvider) as GoogleAuthService;
});

final googleCalendarApiServiceProvider =
    Provider<GoogleCalendarApiService>((ref) {
  return GoogleCalendarApiService(
    ref.watch(googleAuthServiceInstanceProvider).googleSignIn,
  );
});

final syncQueueLocalDatasourceProvider =
    Provider<SyncQueueLocalDatasource>((_) => SyncQueueLocalDatasourceImpl());

final syncQueueRepositoryProvider = Provider<SyncQueueRepository>((ref) {
  return SyncQueueRepositoryImpl(
    ref.watch(syncQueueLocalDatasourceProvider),
  );
});

final calendarSyncServiceProvider = Provider<CalendarSyncService>((ref) {
  return CalendarSyncServiceImpl(
    calendarApiService: ref.watch(googleCalendarApiServiceProvider),
    taskRepository: ref.watch(taskRepositoryProvider),
    syncQueueRepository: ref.watch(syncQueueRepositoryProvider),
    prefs: ref.watch(sharedPreferencesProvider),
  );
});

final calendarSettingsProvider =
    StateNotifierProvider<CalendarSettingsNotifier, CalendarSettingsState>(
        (ref) {
  return CalendarSettingsNotifier(
    prefs: ref.watch(sharedPreferencesProvider),
    googleAuthService: ref.watch(googleAuthServiceInstanceProvider),
    syncService: ref.watch(calendarSyncServiceProvider),
  );
});

final connectivityProvider = StreamProvider<bool>((ref) async* {
  final c = Connectivity();
  final initial = await c.checkConnectivity();
  yield initial.any((r) => r != ConnectivityResult.none);
  await for (final results in c.onConnectivityChanged) {
    yield results.any((r) => r != ConnectivityResult.none);
  }
});
