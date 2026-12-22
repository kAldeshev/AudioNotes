import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/calendar/presentation/providers/calendar_providers.dart';
import '../../../tasks/presentation/providers/providers.dart';
import '../../data/datasources/backup_local_datasource.dart';
import '../../data/repositories/backup_repository_impl.dart';
import '../../data/services/drive_service.dart';
import '../../data/services/encryption_service.dart';
import '../../data/services/export_service.dart';
import '../../domain/repositories/backup_repository.dart';
import '../notifiers/backup_notifier.dart';
import '../state/backup_state.dart';

final driveServiceProvider = Provider<DriveService>((ref) {
  return DriveService(
    ref.watch(googleAuthServiceInstanceProvider).googleSignIn,
  );
});

final encryptionServiceProvider =
    Provider<EncryptionService>((_) => const EncryptionService());

final exportServiceProvider = Provider<ExportService>((_) => ExportService());

final backupLocalDatasourceProvider = Provider<BackupLocalDatasource>(
  (_) => BackupLocalDatasourceImpl(),
);

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepositoryImpl(
    driveService: ref.watch(driveServiceProvider),
    encryptionService: ref.watch(encryptionServiceProvider),
    exportService: ref.watch(exportServiceProvider),
    localDatasource: ref.watch(backupLocalDatasourceProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    taskRepository: ref.watch(taskRepositoryProvider),
    projectRepository: ref.watch(projectRepositoryProvider),
  );
});

final backupProvider =
    StateNotifierProvider<BackupNotifier, BackupState>((ref) {
  return BackupNotifier(
    repository: ref.watch(backupRepositoryProvider),
    authService: ref.watch(googleAuthServiceInstanceProvider),
    prefs: ref.watch(sharedPreferencesProvider),
  );
});
