import 'package:equatable/equatable.dart';

import '../../domain/entities/backup_entry.dart';
import '../../domain/entities/backup_settings.dart';

const _keep = Object();

class BackupState extends Equatable {
  const BackupState({
    required this.settings,
    required this.backups,
    required this.isLoadingBackups,
    required this.isCreatingBackup,
    required this.isRestoring,
    required this.isExporting,
    required this.isImporting,
    this.errorMessage,
    this.successMessage,
  });

  final BackupSettings settings;
  final List<BackupEntry> backups;
  final bool isLoadingBackups;
  final bool isCreatingBackup;
  final bool isRestoring;
  final bool isExporting;
  final bool isImporting;
  final String? errorMessage;
  final String? successMessage;

  bool get isAnyLoading =>
      isLoadingBackups ||
      isCreatingBackup ||
      isRestoring ||
      isExporting ||
      isImporting;

  BackupState copyWith({
    BackupSettings? settings,
    List<BackupEntry>? backups,
    bool? isLoadingBackups,
    bool? isCreatingBackup,
    bool? isRestoring,
    bool? isExporting,
    bool? isImporting,
    Object? errorMessage = _keep,
    Object? successMessage = _keep,
  }) {
    return BackupState(
      settings: settings ?? this.settings,
      backups: backups ?? this.backups,
      isLoadingBackups: isLoadingBackups ?? this.isLoadingBackups,
      isCreatingBackup: isCreatingBackup ?? this.isCreatingBackup,
      isRestoring: isRestoring ?? this.isRestoring,
      isExporting: isExporting ?? this.isExporting,
      isImporting: isImporting ?? this.isImporting,
      errorMessage: identical(errorMessage, _keep)
          ? this.errorMessage
          : errorMessage as String?,
      successMessage: identical(successMessage, _keep)
          ? this.successMessage
          : successMessage as String?,
    );
  }

  @override
  List<Object?> get props => [
        settings,
        backups,
        isLoadingBackups,
        isCreatingBackup,
        isRestoring,
        isExporting,
        isImporting,
        errorMessage,
        successMessage,
      ];
}
