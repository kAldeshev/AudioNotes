import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';
import '../../../tasks/domain/repositories/project_repository.dart';
import '../../../tasks/domain/repositories/task_repository.dart';
import '../../domain/entities/backup_entry.dart';
import '../../domain/entities/export_format.dart';
import '../../domain/entities/import_preview.dart';
import '../../domain/entities/restore_strategy.dart';
import '../../domain/repositories/backup_repository.dart';
import '../datasources/backup_local_datasource.dart';
import '../services/drive_service.dart';
import '../services/encryption_service.dart';
import '../services/export_service.dart';

class BackupRepositoryImpl implements BackupRepository {
  BackupRepositoryImpl({
    required DriveService driveService,
    required EncryptionService encryptionService,
    required ExportService exportService,
    required BackupLocalDatasource localDatasource,
    required SharedPreferences prefs,
    required TaskRepository taskRepository,
    required ProjectRepository projectRepository,
  })  : _driveService = driveService,
        _encryptionService = encryptionService,
        _exportService = exportService,
        _localDatasource = localDatasource,
        _prefs = prefs,
        _taskRepository = taskRepository,
        _projectRepository = projectRepository;

  final DriveService _driveService;
  final EncryptionService _encryptionService;
  final ExportService _exportService;
  final BackupLocalDatasource _localDatasource;
  final SharedPreferences _prefs;
  final TaskRepository _taskRepository;
  final ProjectRepository _projectRepository;

  static const _backupVersion = '1';

  // ─── createBackup ───────────────────────────────────────────────────────────

  @override
  Future<String> createBackup({
    bool encrypt = false,
    String? password,
  }) async {
    final tasks = await _taskRepository.getTasks();
    final projects = await _projectRepository.getProjects();

    final taskMaps = tasks.map((t) => _taskToMap(t)).toList();
    final projectMaps = projects.map((p) => _projectToMap(p)).toList();

    final dataJson = jsonEncode({'tasks': taskMaps, 'projects': projectMaps});
    final checksum = sha256.convert(utf8.encode(dataJson)).toString();

    final info = await PackageInfo.fromPlatform();
    String deviceName;
    try {
      deviceName = Platform.localHostname;
    } catch (_) {
      deviceName = 'Android';
    }

    final now = DateTime.now();
    final payload = {
      'manifest': {
        'version': _backupVersion,
        'app_version': info.version,
        'db_version': AppConstants.dbVersion,
        'created_at': now.millisecondsSinceEpoch,
        'device_name': deviceName,
        'checksum': checksum,
        'is_encrypted': encrypt,
        'task_count': tasks.length,
        'project_count': projects.length,
      },
      'settings': _readSettings(),
      'projects': projectMaps,
      'tasks': taskMaps,
    };

    final jsonBytes = utf8.encode(jsonEncode(payload));
    final compressed = Uint8List.fromList(GZipCodec().encode(jsonBytes));
    final finalBytes = encrypt
        ? _encryptionService.encrypt(compressed, password!)
        : compressed;

    final ts = DateFormat('yyyyMMdd_HHmmss').format(now);
    final filename = 'VoiceToDo_backup_$ts${encrypt ? '.enc' : ''}.gz';

    final folderId = await _driveService.ensureBackupsFolder();
    if (folderId == null) {
      throw Exception('Unable to access Google Drive backup folder.');
    }

    final uploaded = await _driveService.uploadFile(
      finalBytes,
      filename,
      folderId,
    );
    if (uploaded == null) {
      throw Exception('Upload to Google Drive failed.');
    }

    await _driveService.enforceRetention(folderId);

    await _prefs.setString(
      AppConstants.lastBackupTimeKey,
      now.toIso8601String(),
    );
    await _prefs.setString(AppConstants.lastDataHashKey, checksum);

    return filename;
  }

  // ─── restoreFromDrive ────────────────────────────────────────────────────────

  @override
  Future<void> restoreFromDrive(
    String fileId,
    RestoreStrategy strategy, {
    String? password,
  }) async {
    final bytes = await _driveService.downloadFile(fileId);
    if (bytes == null) throw Exception('Failed to download backup from Drive.');

    final payload = _decryptAndDecompress(bytes, password);
    _verifyPayload(payload);
    await _executeRestore(payload, strategy);
  }

  // ─── listBackups ─────────────────────────────────────────────────────────────

  @override
  Future<List<BackupEntry>> listBackups() async {
    final folderId = await _driveService.ensureBackupsFolder();
    if (folderId == null) return [];

    final files = await _driveService.listFiles(folderId);
    return files
        .map((f) => BackupEntry(
              fileId: f.id,
              fileName: f.name,
              createdAt: f.createdAt,
              sizeBytes: f.sizeBytes,
            ))
        .toList();
  }

  // ─── deleteBackup ─────────────────────────────────────────────────────────────

  @override
  Future<void> deleteBackup(String fileId) async {
    await _driveService.deleteFile(fileId);
  }

  // ─── parseImportFile ─────────────────────────────────────────────────────────

  @override
  Future<ImportPreview> parseImportFile(
    String filePath, {
    String? password,
  }) async {
    final isEncryptedGz = filePath.endsWith('.enc.gz');
    if (isEncryptedGz && password == null) {
      return ImportPreview(
        newTaskCount: 0,
        updatedTaskCount: 0,
        skippedTaskCount: 0,
        newProjectCount: 0,
        totalTasksInFile: 0,
        totalProjectsInFile: 0,
        hasSettings: false,
        requiresPassword: true,
        filePath: filePath,
      );
    }

    final fileBytes = await File(filePath).readAsBytes();
    final isCsv = filePath.toLowerCase().endsWith('.csv');

    if (isCsv) {
      return _parseCsvPreview(fileBytes, filePath);
    }

    final payload = _decryptAndDecompress(fileBytes, password);
    final tasks =
        (payload['tasks'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
            [];
    final projects =
        (payload['projects'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
            [];
    final hasSettings = payload['settings'] != null;

    final existingById = await _localDatasource.getExistingTasksById();
    final existingProjectIds = await _localDatasource.getExistingProjectIds();

    var newTasks = 0;
    var updatedTasks = 0;
    var skippedTasks = 0;

    for (final task in tasks) {
      final id = task['id'] as String?;
      if (id == null) {
        newTasks++;
        continue;
      }
      final existing = existingById[id];
      if (existing == null) {
        newTasks++;
      } else {
        final backupMs = task['last_modified'] as int? ?? 0;
        final localMs = existing['last_modified'] as int? ?? 0;
        if (backupMs > localMs) {
          updatedTasks++;
        } else {
          skippedTasks++;
        }
      }
    }

    final newProjects = projects
        .where((p) => !existingProjectIds.contains(p['id'] as String?))
        .length;

    return ImportPreview(
      newTaskCount: newTasks,
      updatedTaskCount: updatedTasks,
      skippedTaskCount: skippedTasks,
      newProjectCount: newProjects,
      totalTasksInFile: tasks.length,
      totalProjectsInFile: projects.length,
      hasSettings: hasSettings,
      requiresPassword: false,
      filePath: filePath,
    );
  }

  // ─── executeImport ───────────────────────────────────────────────────────────

  @override
  Future<void> executeImport(
    String filePath,
    RestoreStrategy strategy, {
    String? password,
  }) async {
    final fileBytes = await File(filePath).readAsBytes();
    final isCsv = filePath.toLowerCase().endsWith('.csv');

    if (isCsv) {
      await _executeCsvImport(fileBytes, strategy);
      return;
    }

    final payload = _decryptAndDecompress(fileBytes, password);
    _verifyPayload(payload);
    await _executeRestore(payload, strategy);
  }

  // ─── exportData ──────────────────────────────────────────────────────────────

  @override
  Future<void> exportData(ExportFormat format) async {
    final tasks = await _taskRepository.getTasks();
    final projects = await _projectRepository.getProjects();

    final Uint8List bytes;
    switch (format) {
      case ExportFormat.json:
        bytes = _exportService.toJson(tasks, projects);
      case ExportFormat.csv:
        bytes = _exportService.toCsv(tasks, projects);
      case ExportFormat.pdf:
        bytes = await _exportService.toPdf(tasks, projects);
    }

    final ts = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final filename = 'AudioNotes_export_$ts${format.extension}';

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$filename');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: format.mimeType)],
    );
  }

  // ─── requestDriveAccess ──────────────────────────────────────────────────────

  @override
  Future<bool> requestDriveAccess() async {
    final folderId = await _driveService.ensureBackupsFolder();
    return folderId != null;
  }

  // ─── computeDataHash ─────────────────────────────────────────────────────────

  @override
  Future<String> computeDataHash() async {
    final tasks = await _taskRepository.getTasks();
    final projects = await _projectRepository.getProjects();
    final taskMaps = tasks.map(_taskToMap).toList();
    final projectMaps = projects.map(_projectToMap).toList();
    final dataJson = jsonEncode({'tasks': taskMaps, 'projects': projectMaps});
    return sha256.convert(utf8.encode(dataJson)).toString();
  }

  // ─── Private helpers ─────────────────────────────────────────────────────────

  Map<String, dynamic> _decryptAndDecompress(
    Uint8List bytes,
    String? password,
  ) {
    var data = bytes;

    if (password != null) {
      try {
        data = _encryptionService.decrypt(data, password);
      } on FormatException {
        rethrow;
      } catch (_) {
        throw const FormatException(
            'Decryption failed. Please check your password.');
      }
    }

    List<int> decompressed;
    try {
      decompressed = GZipCodec().decode(data);
    } catch (_) {
      throw const FormatException(
          'Failed to decompress backup. The file may be corrupted.');
    }

    try {
      return jsonDecode(utf8.decode(decompressed)) as Map<String, dynamic>;
    } catch (_) {
      throw const FormatException(
          'Invalid backup format. The file may be corrupted.');
    }
  }

  void _verifyPayload(Map<String, dynamic> payload) {
    final manifest = payload['manifest'] as Map<String, dynamic>?;
    if (manifest == null) {
      throw const FormatException('Missing manifest in backup file.');
    }

    final dbVersion = manifest['db_version'] as int? ?? 0;
    if (dbVersion > AppConstants.dbVersion) {
      throw FormatException(
        'This backup was created with a newer version of AudioNotes '
        '(DB v$dbVersion). Please update the app.',
      );
    }

    final storedChecksum = manifest['checksum'] as String? ?? '';
    if (storedChecksum.isNotEmpty) {
      final tasks = payload['tasks'] ?? [];
      final projects = payload['projects'] ?? [];
      final dataJson = jsonEncode({'tasks': tasks, 'projects': projects});
      final computed = sha256.convert(utf8.encode(dataJson)).toString();
      if (computed != storedChecksum) {
        throw const FormatException(
            'Backup checksum mismatch. The file may be corrupted.');
      }
    }
  }

  Future<void> _executeRestore(
    Map<String, dynamic> payload,
    RestoreStrategy strategy,
  ) async {
    final taskRows = (payload['tasks'] as List<dynamic>?)
            ?.cast<Map<String, dynamic>>()
            .map(_withCompletionDate)
            .toList() ??
        [];
    final projectRows =
        (payload['projects'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
            [];

    if (strategy == RestoreStrategy.replace) {
      await _localDatasource.clearAllTasks();
      await _localDatasource.clearAllCustomProjects();
      await _localDatasource.batchInsertProjects(projectRows);
      await _localDatasource.batchInsertTasks(taskRows);
    } else {
      // Merge
      final existingById = await _localDatasource.getExistingTasksById();
      final existingProjectIds = await _localDatasource.getExistingProjectIds();

      for (final row in projectRows) {
        final id = row['id'] as String?;
        if (id != null && !existingProjectIds.contains(id)) {
          await _localDatasource.upsertProject(row);
        }
      }

      for (final row in taskRows) {
        final id = row['id'] as String?;
        if (id == null) continue;

        final existing = existingById[id];
        if (existing == null) {
          await _localDatasource.upsertTask(row);
          continue;
        }

        final backupMs = row['last_modified'] as int? ?? 0;
        final localMs = existing['last_modified'] as int? ?? 0;
        if (backupMs <= localMs) continue;

        // Backup is newer — apply but preserve local calendar linkage
        final mergedRow = Map<String, dynamic>.from(row);
        final localEventId = existing['calendar_event_id'] as String?;
        if (localEventId != null) {
          mergedRow['calendar_event_id'] = localEventId;
          mergedRow['calendar_sync_state'] = existing['calendar_sync_state'];
        }
        await _localDatasource.upsertTask(mergedRow);
      }
    }

    _applySettings(payload['settings'] as Map<String, dynamic>?);
  }

  void _applySettings(Map<String, dynamic>? settings) {
    if (settings == null) return;

    void set(String key, String? value) {
      if (value != null) _prefs.setString(key, value);
    }

    set(AppConstants.themeModeKey, settings['theme_mode'] as String?);
    set(AppConstants.languageKey, settings['app_language'] as String?);
    set(AppConstants.currentProjectPrefKey,
        settings['current_project_id'] as String?);

    final calEnabled = settings['calendar_sync_enabled'] as bool?;
    if (calEnabled != null) {
      _prefs.setBool(AppConstants.calendarSyncEnabledKey, calEnabled);
    }

    set(AppConstants.calendarSyncModeKey,
        settings['calendar_sync_mode'] as String?);
  }

  Map<String, dynamic> _readSettings() => {
        'theme_mode': _prefs.getString(AppConstants.themeModeKey),
        'app_language': _prefs.getString(AppConstants.languageKey),
        'current_project_id':
            _prefs.getString(AppConstants.currentProjectPrefKey),
        'calendar_sync_enabled':
            _prefs.getBool(AppConstants.calendarSyncEnabledKey),
        'calendar_sync_mode':
            _prefs.getString(AppConstants.calendarSyncModeKey),
      };

  Future<ImportPreview> _parseCsvPreview(
    Uint8List bytes,
    String filePath,
  ) async {
    final lines = utf8.decode(bytes).split('\n');
    if (lines.isEmpty) {
      return ImportPreview(
        newTaskCount: 0,
        updatedTaskCount: 0,
        skippedTaskCount: 0,
        newProjectCount: 0,
        totalTasksInFile: 0,
        totalProjectsInFile: 0,
        hasSettings: false,
        requiresPassword: false,
        filePath: filePath,
        warningMessage: 'File is empty.',
      );
    }

    final dataLines = lines.skip(1).where((l) => l.trim().isNotEmpty).toList();
    final existingById = await _localDatasource.getExistingTasksById();

    var newTasks = 0;
    var updatedTasks = 0;
    const skippedTasks = 0;

    for (final line in dataLines) {
      final fields = _parseCsvLine(line);
      if (fields.isEmpty) continue;
      final id = fields[0].trim();
      if (id.isEmpty || !existingById.containsKey(id)) {
        newTasks++;
      } else {
        updatedTasks++;
      }
    }

    return ImportPreview(
      newTaskCount: newTasks,
      updatedTaskCount: updatedTasks,
      skippedTaskCount: skippedTasks,
      newProjectCount: 0,
      totalTasksInFile: dataLines.length,
      totalProjectsInFile: 0,
      hasSettings: false,
      requiresPassword: false,
      filePath: filePath,
      warningMessage:
          'CSV import assigns all tasks to Inbox. Projects are not imported.',
    );
  }

  Future<void> _executeCsvImport(
    Uint8List bytes,
    RestoreStrategy strategy,
  ) async {
    final lines = utf8.decode(bytes).split('\n');
    if (lines.length < 2) return;

    final existingById = await _localDatasource.getExistingTasksById();
    final now = DateTime.now().millisecondsSinceEpoch;

    for (final line in lines.skip(1)) {
      if (line.trim().isEmpty) continue;
      final fields = _parseCsvLine(line);
      if (fields.length < 2) continue;

      final id = fields[0].trim().isNotEmpty ? fields[0].trim() : null;
      final title = fields.length > 1 ? fields[1].trim() : '';
      if (title.isEmpty) continue;

      final isCompleted =
          fields.length > 2 ? fields[2].trim().toLowerCase() == 'yes' : false;

      final existing = id != null ? existingById[id] : null;
      if (existing != null && strategy == RestoreStrategy.merge) {
        // Keep local version — skip
        continue;
      }

      final taskId = id ?? _generateId();
      final row = <String, dynamic>{
        'id': taskId,
        'title': title,
        'is_completed': isCompleted ? 1 : 0,
        'completed_at': isCompleted ? now : null,
        'created_at': now,
        'priority': fields.length > 3 ? fields[3].trim() : 'none',
        'category': fields.length > 4 ? fields[4].trim() : 'other',
        'project_id': AppConstants.inboxProjectId,
        'subtasks': '[]',
        'recurrence_exceptions': '[]',
        'calendar_sync_state': 'noCalendarEvent',
        'last_modified': now,
        'is_recurring': 0,
        'is_occurrence': 0,
      };
      await _localDatasource.upsertTask(row);
    }
  }

  List<String> _parseCsvLine(String line) {
    final result = <String>[];
    var inQuotes = false;
    final current = StringBuffer();

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        result.add(current.toString());
        current.clear();
      } else {
        current.write(char);
      }
    }
    result.add(current.toString());
    return result;
  }

  String _generateId() {
    // Simple pseudo-unique ID for CSV import fallback
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rand = ts % 999999;
    return 'csv_${ts}_$rand';
  }

  Map<String, dynamic> _taskToMap(Task task) {
    // Re-use the existing serialisation from TaskModel
    return {
      'id': task.id,
      'title': task.title,
      'is_completed': task.isCompleted ? 1 : 0,
      'completed_at': task.completedAt?.millisecondsSinceEpoch,
      'created_at': task.createdAt.millisecondsSinceEpoch,
      'due_date': task.dueDate?.millisecondsSinceEpoch,
      'priority': task.priority.name,
      'subtasks': jsonEncode(task.subtasks
          .map((s) => {
                'id': s.id,
                'title': s.title,
                'is_completed': s.isCompleted ? 1 : 0,
              })
          .toList()),
      'category': task.category.name,
      'reminder_at': task.reminderAt?.millisecondsSinceEpoch,
      'project_id': task.projectId,
      'calendar_event_id': task.calendarEventId,
      'calendar_sync_state': task.calendarSyncState.name,
      'last_modified': task.lastModified.millisecondsSinceEpoch,
      'last_synced': task.lastSynced?.millisecondsSinceEpoch,
      'is_recurring': task.isRecurring ? 1 : 0,
      'rrule': task.rrule,
      'recurrence_exceptions': jsonEncode(task.recurrenceExceptions
          .map((d) => d.millisecondsSinceEpoch)
          .toList()),
      'parent_recurring_task_id': task.parentRecurringTaskId,
      'occurrence_date': task.occurrenceDate?.millisecondsSinceEpoch,
      'is_occurrence': task.isOccurrence ? 1 : 0,
      'recurrence_at': task.recurrenceAt?.millisecondsSinceEpoch,
      'description': task.description,
      'status': task.status,
      'assignee_ids':
          task.assigneeIds == null ? null : jsonEncode(task.assigneeIds),
    };
  }

  Map<String, dynamic> _withCompletionDate(Map<String, dynamic> row) {
    if (row['completed_at'] != null ||
        (row['is_completed'] as int? ?? 0) != 1) {
      return row;
    }

    final lastModified = row['last_modified'] as int? ?? 0;
    final createdAt = row['created_at'] as int?;
    return {
      ...row,
      'completed_at': lastModified > 0 ? lastModified : createdAt,
    };
  }

  Map<String, dynamic> _projectToMap(Project project) => {
        'id': project.id,
        'name': project.name,
        'created_at': project.createdAt.millisecondsSinceEpoch,
        'color': project.color,
      };
}
