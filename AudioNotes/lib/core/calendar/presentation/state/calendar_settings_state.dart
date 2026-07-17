import 'package:equatable/equatable.dart';

import '../../domain/entities/sync_mode.dart';

class CalendarSettingsState extends Equatable {
  final bool isSyncEnabled;
  final SyncMode syncMode;
  final bool isRequestingPermission;
  final String? errorMessage;

  const CalendarSettingsState({
    this.isSyncEnabled = false,
    this.syncMode = SyncMode.twoWay,
    this.isRequestingPermission = false,
    this.errorMessage,
  });

  static const Object _keep = Object();

  CalendarSettingsState copyWith({
    bool? isSyncEnabled,
    SyncMode? syncMode,
    bool? isRequestingPermission,
    Object? errorMessage = _keep,
  }) =>
      CalendarSettingsState(
        isSyncEnabled: isSyncEnabled ?? this.isSyncEnabled,
        syncMode: syncMode ?? this.syncMode,
        isRequestingPermission:
            isRequestingPermission ?? this.isRequestingPermission,
        errorMessage: identical(errorMessage, _keep)
            ? this.errorMessage
            : errorMessage as String?,
      );

  @override
  List<Object?> get props =>
      [isSyncEnabled, syncMode, isRequestingPermission, errorMessage];
}
