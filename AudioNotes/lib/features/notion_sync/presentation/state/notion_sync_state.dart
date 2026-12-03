import 'package:equatable/equatable.dart';

import '../../domain/entities/notion_entities.dart';
import '../../domain/entities/tracker_info.dart';

class NotionSyncState extends Equatable {
  const NotionSyncState({
    this.isConnected = false,
    this.databases = const {},
    this.trackers = const {},
    this.isSyncing = false,
    this.lastSyncedAt,
    this.errorMessage,
  });

  final bool isConnected;

  /// Project id → Notion database. A database belongs to one project only.
  final Map<String, NotionDataSource> databases;

  /// Project id → options of its database, as of the last sync.
  final Map<String, TrackerInfo> trackers;
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final String? errorMessage;

  static const Object _keep = Object();

  NotionSyncState copyWith({
    bool? isConnected,
    Map<String, NotionDataSource>? databases,
    Map<String, TrackerInfo>? trackers,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    Object? errorMessage = _keep,
  }) =>
      NotionSyncState(
        isConnected: isConnected ?? this.isConnected,
        databases: databases ?? this.databases,
        trackers: trackers ?? this.trackers,
        isSyncing: isSyncing ?? this.isSyncing,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        errorMessage: identical(errorMessage, _keep)
            ? this.errorMessage
            : errorMessage as String?,
      );

  @override
  List<Object?> get props =>
      [isConnected, databases, trackers, isSyncing, lastSyncedAt, errorMessage];
}
