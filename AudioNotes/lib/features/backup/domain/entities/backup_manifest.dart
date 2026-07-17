import 'package:equatable/equatable.dart';

class BackupManifest extends Equatable {
  const BackupManifest({
    required this.version,
    required this.appVersion,
    required this.dbVersion,
    required this.createdAt,
    required this.deviceName,
    required this.checksum,
    required this.isEncrypted,
    required this.taskCount,
    required this.projectCount,
  });

  final String version;
  final String appVersion;
  final int dbVersion;
  final DateTime createdAt;
  final String deviceName;
  final String checksum;
  final bool isEncrypted;
  final int taskCount;
  final int projectCount;

  factory BackupManifest.fromMap(Map<String, dynamic> map) {
    return BackupManifest(
      version: map['version'] as String? ?? '1',
      appVersion: map['app_version'] as String? ?? 'unknown',
      dbVersion: map['db_version'] as int? ?? 0,
      createdAt:
          DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int? ?? 0),
      deviceName: map['device_name'] as String? ?? 'Unknown',
      checksum: map['checksum'] as String? ?? '',
      isEncrypted: map['is_encrypted'] as bool? ?? false,
      taskCount: map['task_count'] as int? ?? 0,
      projectCount: map['project_count'] as int? ?? 0,
    );
  }

  @override
  List<Object?> get props => [
        version,
        appVersion,
        dbVersion,
        createdAt,
        deviceName,
        checksum,
        isEncrypted,
        taskCount,
        projectCount,
      ];
}
