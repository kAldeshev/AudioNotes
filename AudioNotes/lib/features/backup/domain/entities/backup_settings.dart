import 'package:equatable/equatable.dart';

enum BackupFrequency {
  manual,
  daily,
  weekly,
  monthly;

  String get label {
    switch (this) {
      case BackupFrequency.manual:
        return 'Manual';
      case BackupFrequency.daily:
        return 'Daily';
      case BackupFrequency.weekly:
        return 'Weekly';
      case BackupFrequency.monthly:
        return 'Monthly';
    }
  }

  Duration? get threshold {
    switch (this) {
      case BackupFrequency.manual:
        return null;
      case BackupFrequency.daily:
        return const Duration(days: 1);
      case BackupFrequency.weekly:
        return const Duration(days: 7);
      case BackupFrequency.monthly:
        return const Duration(days: 30);
    }
  }
}

const _keep = Object();

class BackupSettings extends Equatable {
  const BackupSettings({
    required this.isEnabled,
    required this.frequency,
    required this.encryptionEnabled,
    this.lastBackupAt,
    required this.isDriveAuthorized,
  });

  final bool isEnabled;
  final BackupFrequency frequency;
  final bool encryptionEnabled;
  final DateTime? lastBackupAt;
  final bool isDriveAuthorized;

  BackupSettings copyWith({
    bool? isEnabled,
    BackupFrequency? frequency,
    bool? encryptionEnabled,
    Object? lastBackupAt = _keep,
    bool? isDriveAuthorized,
  }) {
    return BackupSettings(
      isEnabled: isEnabled ?? this.isEnabled,
      frequency: frequency ?? this.frequency,
      encryptionEnabled: encryptionEnabled ?? this.encryptionEnabled,
      lastBackupAt: identical(lastBackupAt, _keep)
          ? this.lastBackupAt
          : lastBackupAt as DateTime?,
      isDriveAuthorized: isDriveAuthorized ?? this.isDriveAuthorized,
    );
  }

  @override
  List<Object?> get props => [
        isEnabled,
        frequency,
        encryptionEnabled,
        lastBackupAt,
        isDriveAuthorized
      ];
}
