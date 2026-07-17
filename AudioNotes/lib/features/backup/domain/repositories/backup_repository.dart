import '../entities/backup_entry.dart';
import '../entities/export_format.dart';
import '../entities/import_preview.dart';
import '../entities/restore_strategy.dart';

abstract class BackupRepository {
  Future<String> createBackup({bool encrypt = false, String? password});

  Future<void> restoreFromDrive(
    String fileId,
    RestoreStrategy strategy, {
    String? password,
  });

  Future<List<BackupEntry>> listBackups();

  Future<void> deleteBackup(String fileId);

  Future<ImportPreview> parseImportFile(
    String filePath, {
    String? password,
  });

  Future<void> executeImport(
    String filePath,
    RestoreStrategy strategy, {
    String? password,
  });

  Future<void> exportData(ExportFormat format);

  Future<bool> requestDriveAccess();

  Future<String> computeDataHash();
}
