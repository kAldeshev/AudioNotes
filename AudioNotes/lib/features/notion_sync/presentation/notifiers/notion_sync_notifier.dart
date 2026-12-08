import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../domain/entities/notion_entities.dart';
import '../../domain/entities/tracker_info.dart';
import '../../domain/services/notion_sync_service.dart';
import '../state/notion_sync_state.dart';

class NotionSyncNotifier extends StateNotifier<NotionSyncState> {
  NotionSyncNotifier({
    required NotionSyncService service,
    required FlutterSecureStorage secureStorage,
    required SharedPreferences prefs,
    required Future<void> Function() reloadTasks,
  })  : _service = service,
        _secureStorage = secureStorage,
        _prefs = prefs,
        _reloadTasks = reloadTasks,
        super(_load(prefs));

  static const _tokenKey = 'notion_token';
  static const _debounce = Duration(seconds: 3);

  final NotionSyncService _service;
  final FlutterSecureStorage _secureStorage;
  final SharedPreferences _prefs;
  final Future<void> Function() _reloadTasks;
  Timer? _timer;
  bool _syncAgain = false;
  bool _fullAgain = false;
  bool _reloading = false;

  static Map<String, TrackerInfo> _loadTrackers(SharedPreferences prefs) {
    final json = prefs.getString(AppConstants.notionTrackersKey);
    if (json == null) return const {};
    try {
      return (jsonDecode(json) as Map<String, dynamic>).map((id, value) =>
          MapEntry(id, TrackerInfo.fromJson(value as Map<String, dynamic>)));
    } catch (_) {
      return const {};
    }
  }

  static NotionSyncState _load(SharedPreferences prefs) {
    final json = prefs.getString(AppConstants.notionProjectDatabasesKey);
    if (json != null) {
      try {
        final map = jsonDecode(json) as Map<String, dynamic>;
        return NotionSyncState(
          isConnected: prefs.getBool(AppConstants.notionConnectedKey) ?? false,
          trackers: _loadTrackers(prefs),
          databases: map.map((projectId, value) {
            final db = value as Map<String, dynamic>;
            return MapEntry(
              projectId,
              NotionDataSource(
                id: db['id'] as String,
                title: db['title'] as String,
              ),
            );
          }),
        );
      } catch (_) {}
    }
    // Earlier builds had a single database whose new tasks went to the Inbox.
    final legacyId = prefs.getString(AppConstants.notionDataSourceIdKey);
    return NotionSyncState(
      isConnected: legacyId != null ||
          (prefs.getBool(AppConstants.notionConnectedKey) ?? false),
      databases: {
        if (legacyId != null)
          AppConstants.inboxProjectId: NotionDataSource(
            id: legacyId,
            title: prefs.getString(AppConstants.notionDatabaseTitleKey) ??
                tr('Notion'),
          ),
      },
    );
  }

  Future<void> _save(Map<String, NotionDataSource> databases) async {
    await _prefs.setString(
      AppConstants.notionProjectDatabasesKey,
      jsonEncode(databases.map(
        (projectId, db) => MapEntry(projectId, {
          'id': db.id,
          'title': db.title,
        }),
      )),
    );
    await _prefs.setBool(AppConstants.notionConnectedKey, true);
    await _prefs.remove(AppConstants.notionDataSourceIdKey);
    await _prefs.remove(AppConstants.notionDatabaseTitleKey);
  }

  Future<List<NotionDataSource>> listDatabases([String? token]) async {
    final value = token ?? await _secureStorage.read(key: _tokenKey);
    if (value == null) {
      throw const NotionException('Reconnect Notion: the token is missing.');
    }
    return _service.listDataSources(value);
  }

  /// Checks the token before storing it.
  Future<void> connect(String token) async {
    await _service.listDataSources(token);
    await _secureStorage.write(key: _tokenKey, value: token);
    await _save(state.databases);
    if (mounted) {
      state = state.copyWith(isConnected: true, errorMessage: null);
    }
  }

  /// Links a project to [database], or stops syncing it when null.
  Future<void> setDatabase(
    String projectId,
    NotionDataSource? database,
  ) async {
    final updated = {...state.databases}..remove(projectId);
    var changedTasks = false;
    if (database != null) {
      final previousOwner = updated.entries
          .where((e) => e.value == database)
          .map((e) => e.key)
          .firstOrNull;
      updated.remove(previousOwner);
      // Tasks of this database follow it, including those left in the Inbox.
      final from = previousOwner ??
          (updated.containsKey(AppConstants.inboxProjectId)
              ? null
              : AppConstants.inboxProjectId);
      if (from != null && from != projectId) {
        await _service.reassignTasks(
          dataSourceId: database.id,
          fromProjectId: from,
          toProjectId: projectId,
        );
        changedTasks = true;
      }
      updated[projectId] = database;
    }
    await _save(updated);
    if (!mounted) return;
    state = state.copyWith(
      databases: updated,
      trackers: {...state.trackers}..remove(projectId),
    );
    if (changedTasks) await _reload();
    if (database != null) await sync();
  }

  /// Links are kept, so reconnecting the same databases creates no duplicates.
  Future<void> disconnect() async {
    _timer?.cancel();
    _syncAgain = false;
    await _prefs.remove(AppConstants.notionConnectedKey);
    await _prefs.remove(AppConstants.notionProjectDatabasesKey);
    await _prefs.remove(AppConstants.notionTrackersKey);
    await _prefs.remove(AppConstants.notionDataSourceIdKey);
    await _prefs.remove(AppConstants.notionDatabaseTitleKey);
    try {
      await _secureStorage.delete(key: _tokenKey);
    } catch (_) {}
    if (mounted) state = NotionSyncState(isSyncing: state.isSyncing);
  }

  void onTasksChanged() {
    if (_reloading || !state.isConnected) return;
    _timer?.cancel();
    _timer = Timer(_debounce, () => unawaited(sync()));
  }

  /// A [full] sync also re-reads every checklist.
  Future<void> sync({bool full = false}) async {
    if (!mounted || !state.isConnected || state.databases.isEmpty) return;
    if (state.isSyncing) {
      _syncAgain = true;
      _fullAgain = _fullAgain || full;
      return;
    }
    final databases = state.databases;
    state = state.copyWith(isSyncing: true, errorMessage: null);

    String? error;
    var reload = false;
    try {
      final token = await _secureStorage.read(key: _tokenKey);
      if (token == null) {
        throw const NotionException('Reconnect Notion: the token is missing.');
      }
      final result = await _service.sync(
        token: token,
        targets: databases.map((id, db) => MapEntry(id, db.id)),
        full: full,
      );
      reload = result.pulled > 0;
      await _saveTrackers(result.trackers, databases);
      if (result.failed > 0) {
        error = '${result.failed} item(s) could not be synced. Check that '
            'every database is shared with the integration.';
      }
    } on NotionException catch (e) {
      error = e.message;
      reload = true; // the run may have stopped halfway
    } catch (_) {
      error = tr('Notion sync failed.');
      reload = true;
    }

    if (reload && mounted) await _reload();
    if (!mounted) return;
    state = state.copyWith(
      isSyncing: false,
      lastSyncedAt: error == null ? DateTime.now() : null,
      errorMessage: state.isConnected ? error : null,
    );
    if (_syncAgain) {
      _syncAgain = false;
      if (_fullAgain) {
        _fullAgain = false;
        unawaited(sync(full: true));
      } else {
        onTasksChanged();
      }
    }
  }

  Future<void> _saveTrackers(
    Map<String, TrackerInfo> loaded,
    Map<String, NotionDataSource> syncedWith,
  ) async {
    if (!mounted || !state.isConnected) return;
    final trackers = {
      ...state.trackers,
      // Skip projects that were relinked while the sync was running.
      for (final e in loaded.entries)
        if (state.databases[e.key] == syncedWith[e.key]) e.key: e.value,
    }..removeWhere((id, _) => !state.databases.containsKey(id));
    state = state.copyWith(trackers: trackers);
    await _prefs.setString(
      AppConstants.notionTrackersKey,
      jsonEncode(trackers.map((id, info) => MapEntry(id, info.toJson()))),
    );
  }

  Future<void> _reload() async {
    _reloading = true;
    try {
      await _reloadTasks();
    } finally {
      _reloading = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
