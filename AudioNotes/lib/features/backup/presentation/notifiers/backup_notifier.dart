import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/auth/data/services/google_auth_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../data/services/drive_service.dart';
import '../../domain/entities/backup_settings.dart';
import '../../domain/entities/export_format.dart';
import '../../domain/entities/import_preview.dart';
import '../../domain/entities/restore_strategy.dart';
import '../../domain/repositories/backup_repository.dart';
import '../state/backup_state.dart';

class BackupNotifier extends StateNotifier<BackupState> {
  BackupNotifier({
    required BackupRepository repository,
    required GoogleAuthService authService,
    required SharedPreferences prefs,
  })  : _repository = repository,
        _authService = authService,
        _prefs = prefs,
        super(BackupState(
          settings: _loadSettings(prefs),
          backups: const [],
          isLoadingBackups: false,
          isCreatingBackup: false,
          isRestoring: false,
          isExporting: false,
          isImporting: false,
        ));

  final BackupRepository _repository;
  final GoogleAuthService _authService;
  final SharedPreferences _prefs;

  // ─── Load backup list ─────────────────────────────────────────────────────────

  Future<void> loadBackups() async {
    state = state.copyWith(isLoadingBackups: true, errorMessage: null);
    try {
      final backups = await _repository.listBackups();
      state = state.copyWith(isLoadingBackups: false, backups: backups);
    } catch (e) {
      state = state.copyWith(
        isLoadingBackups: false,
        errorMessage: tr('Failed to load backups: {0}', {'0': _reason(e)}),
      );
    }
  }

  // ─── Create backup ────────────────────────────────────────────────────────────

  /// [interactive] is false for the automatic backup at launch, which must
  /// not pop up Google's permission screen.
  Future<void> createBackup({
    bool encrypt = false,
    String? password,
    bool interactive = true,
  }) async {
    state = state.copyWith(
      isCreatingBackup: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      // Shows nothing when Drive access is already granted.
      if (interactive) await _authService.requestDriveScope();
      final filename = await _repository.createBackup(
        encrypt: encrypt,
        password: password,
      );
      final now = DateTime.now();
      await _prefs.setString(
          AppConstants.lastBackupTimeKey, now.toIso8601String());
      state = state.copyWith(
        isCreatingBackup: false,
        settings: state.settings.copyWith(lastBackupAt: now),
        successMessage: tr('Backup created: {0}', {'0': filename}),
      );
      unawaited(loadBackups());
    } catch (e) {
      state = state.copyWith(
        isCreatingBackup: false,
        errorMessage: tr('Backup failed: {0}', {'0': _reason(e)}),
      );
    }
  }

  // ─── Delete backup ────────────────────────────────────────────────────────────

  Future<void> deleteBackup(String fileId) async {
    try {
      await _repository.deleteBackup(fileId);
      unawaited(loadBackups());
    } catch (e) {
      state = state.copyWith(
        errorMessage: tr('Delete failed: {0}', {'0': _reason(e)}),
      );
    }
  }

  // ─── Restore ─────────────────────────────────────────────────────────────────

  Future<void> restoreFromDrive(
    String fileId,
    RestoreStrategy strategy, {
    String? password,
  }) async {
    state = state.copyWith(
      isRestoring: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      await _repository.restoreFromDrive(
        fileId,
        strategy,
        password: password,
      );
      state = state.copyWith(
        isRestoring: false,
        successMessage:
            tr('Restore complete. Reload the app to see all changes.'),
      );
    } catch (e) {
      state = state.copyWith(
        isRestoring: false,
        errorMessage: tr('Restore failed: {0}', {'0': _reason(e)}),
      );
    }
  }

  // ─── Import ───────────────────────────────────────────────────────────────────

  /// Null when the file can't be read; the error message says why.
  Future<ImportPreview?> getImportPreview(
    String filePath, {
    String? password,
  }) async {
    try {
      return await _repository.parseImportFile(filePath, password: password);
    } catch (e) {
      state = state.copyWith(
        errorMessage: tr('Import failed: {0}', {'0': _reason(e)}),
      );
      return null;
    }
  }

  Future<void> executeImport(
    String filePath,
    RestoreStrategy strategy, {
    String? password,
  }) async {
    state = state.copyWith(
      isImporting: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      await _repository.executeImport(
        filePath,
        strategy,
        password: password,
      );
      state = state.copyWith(
        isImporting: false,
        successMessage: tr('Import complete.'),
      );
    } catch (e) {
      state = state.copyWith(
        isImporting: false,
        errorMessage: tr('Import failed: {0}', {'0': _reason(e)}),
      );
    }
  }

  // ─── Export ───────────────────────────────────────────────────────────────────

  Future<void> exportData(ExportFormat format) async {
    state = state.copyWith(
      isExporting: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      await _repository.exportData(format);
      state = state.copyWith(
        isExporting: false,
        successMessage: tr('{0} export ready.', {'0': format.label}),
      );
    } catch (e) {
      state = state.copyWith(
        isExporting: false,
        errorMessage: tr('Export failed: {0}', {'0': _reason(e)}),
      );
    }
  }

  // ─── Drive access ─────────────────────────────────────────────────────────────

  Future<void> enableDriveBackup() async {
    try {
      final granted = await _authService.requestDriveScope();
      if (!granted) {
        state = state.copyWith(
          errorMessage: tr(
              'Drive access denied. Enable it in your Google account settings.'),
        );
        return;
      }
      await _prefs.setBool(AppConstants.backupDriveAuthorizedKey, true);
      state = state.copyWith(
        settings: state.settings.copyWith(isDriveAuthorized: true),
      );
      unawaited(loadBackups());
    } catch (e) {
      state = state.copyWith(
        errorMessage: tr('Drive setup failed: {0}', {'0': _reason(e)}),
      );
    }
  }

  // ─── Settings ─────────────────────────────────────────────────────────────────

  Future<void> toggleEnabled(bool value) async {
    await _prefs.setBool(AppConstants.backupEnabledKey, value);
    state = state.copyWith(
      settings: state.settings.copyWith(isEnabled: value),
    );
  }

  Future<void> updateFrequency(BackupFrequency frequency) async {
    await _prefs.setString(AppConstants.backupFrequencyKey, frequency.name);
    state = state.copyWith(
      settings: state.settings.copyWith(frequency: frequency),
    );
  }

  Future<void> toggleEncryption(bool value) async {
    await _prefs.setBool(AppConstants.backupEncryptionEnabledKey, value);
    state = state.copyWith(
      settings: state.settings.copyWith(encryptionEnabled: value),
    );
  }

  void clearMessages() {
    state = state.copyWith(
      errorMessage: null,
      successMessage: null,
    );
  }

  // ─── Auto-backup ─────────────────────────────────────────────────────────────

  Future<void> maybeAutoBackup() async {
    final s = state.settings;
    if (!s.isEnabled || !s.isDriveAuthorized || s.encryptionEnabled) return;
    if (s.frequency == BackupFrequency.manual) return;

    final lastStr = _prefs.getString(AppConstants.lastBackupTimeKey);
    if (lastStr != null) {
      final last = DateTime.tryParse(lastStr);
      if (last != null &&
          DateTime.now().difference(last) < s.frequency.threshold!) {
        return;
      }
    }

    try {
      final hash = await _repository.computeDataHash();
      final lastHash = _prefs.getString(AppConstants.lastDataHashKey);
      if (hash == lastHash && lastStr != null) return;

      unawaited(createBackup(interactive: false).catchError((_) {}));
    } catch (_) {}
  }

  // ─── Private ─────────────────────────────────────────────────────────────────

  static String _reason(Object e) => switch (e) {
        DriveException(:final message) => tr(message),
        FormatException(:final message) => tr(message),
        _ => e.toString().replaceFirst('Exception: ', ''),
      };

  static BackupSettings _loadSettings(SharedPreferences prefs) {
    final isEnabled = prefs.getBool(AppConstants.backupEnabledKey) ?? false;
    final frequencyName =
        prefs.getString(AppConstants.backupFrequencyKey) ?? 'manual';
    final frequency = BackupFrequency.values.firstWhere(
      (f) => f.name == frequencyName,
      orElse: () => BackupFrequency.manual,
    );
    final encryptionEnabled =
        prefs.getBool(AppConstants.backupEncryptionEnabledKey) ?? false;
    final isDriveAuthorized =
        prefs.getBool(AppConstants.backupDriveAuthorizedKey) ?? false;
    final lastBackupStr = prefs.getString(AppConstants.lastBackupTimeKey);
    final lastBackupAt =
        lastBackupStr != null ? DateTime.tryParse(lastBackupStr) : null;

    return BackupSettings(
      isEnabled: isEnabled,
      frequency: frequency,
      encryptionEnabled: encryptionEnabled,
      lastBackupAt: lastBackupAt,
      isDriveAuthorized: isDriveAuthorized,
    );
  }
}
