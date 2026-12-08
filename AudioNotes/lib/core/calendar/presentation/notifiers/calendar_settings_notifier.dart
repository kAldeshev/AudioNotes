import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/auth/data/services/google_auth_service.dart';
import '../../../../core/calendar/domain/entities/sync_mode.dart';
import '../../../../core/calendar/domain/services/calendar_sync_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../state/calendar_settings_state.dart';

class CalendarSettingsNotifier extends StateNotifier<CalendarSettingsState> {
  final SharedPreferences _prefs;
  final GoogleAuthService _googleAuthService;
  final CalendarSyncService _syncService;

  CalendarSettingsNotifier({
    required SharedPreferences prefs,
    required GoogleAuthService googleAuthService,
    required CalendarSyncService syncService,
  })  : _prefs = prefs,
        _googleAuthService = googleAuthService,
        _syncService = syncService,
        super(CalendarSettingsState(
          isSyncEnabled:
              prefs.getBool(AppConstants.calendarSyncEnabledKey) ?? false,
          syncMode: SyncMode.fromString(
              prefs.getString(AppConstants.calendarSyncModeKey)),
        ));

  Future<void> toggleSync(bool enabled) async {
    if (enabled) {
      state = state.copyWith(isRequestingPermission: true, errorMessage: null);
      final granted = await _googleAuthService.requestCalendarScope();
      if (!granted) {
        state = state.copyWith(
          isRequestingPermission: false,
          errorMessage: tr('Calendar permission denied'),
        );
        return;
      }
      await _prefs.setBool(AppConstants.calendarSyncEnabledKey, true);
      state = state.copyWith(
        isSyncEnabled: true,
        isRequestingPermission: false,
      );
      await syncNow();
    } else {
      await _prefs.setBool(AppConstants.calendarSyncEnabledKey, false);
      state = state.copyWith(isSyncEnabled: false);
    }
  }

  Future<void> syncNow() async {
    state = state.copyWith(isRequestingPermission: true);
    await _syncService.triggerFullSync();
    if (!mounted) return;
    state = state.copyWith(
      isRequestingPermission: false,
      errorMessage: _syncService.lastError,
    );
  }

  Future<void> setSyncMode(SyncMode mode) async {
    await _prefs.setString(AppConstants.calendarSyncModeKey, mode.name);
    state = state.copyWith(syncMode: mode);
  }

  void clearError() => state = state.copyWith(errorMessage: null);
}
