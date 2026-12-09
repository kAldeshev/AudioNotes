import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../tasks/data/models/project_model.dart';
import '../../../tasks/domain/entities/priority.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';
import '../../../tasks/domain/entities/task_category.dart';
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
    await _driveService.uploadFile(finalBytes, filename, folderId);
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

    final payload = _decryptAndDecompress(bytes, password);
    _verifyPayload(payload);
    await _executeRestore(payload, strategy);
  }

  // ─── listBackups ─────────────────────────────────────────────────────────────

  @override
  Future<List<BackupEntry>> listBackups() async {
    final folderId = await _driveService.ensureBackupsFolder();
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
    try {
      await _driveService.ensureBackupsFolder();
      return true;
    } catch (_) {
      return false;
    }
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

    final isGzip = data.length > 1 && data[0] == 0x1f && data[1] == 0x8b;
    List<int> raw = data;
    if (isGzip) {
      try {
        raw = GZipCodec().decode(data);
      } catch (_) {
        throw const FormatException(
            'Failed to decompress backup. The file may be corrupted.');
      }
    }

    Object? decoded;
    try {
      var text = utf8.decode(raw);
      if (text.startsWith('\uFEFF')) text = text.substring(1);
      decoded = jsonDecode(text);
    } catch (_) {
      throw const FormatException(
          'Invalid backup format. The file may be corrupted.');
    }
    if (decoded is! Map<String, dynamic> || decoded['tasks'] is! List) {
      throw const FormatException('The file has no AudioNotes tasks.');
    }
    return decoded;
  }

  void _verifyPayload(Map<String, dynamic> payload) {
    final manifest = payload['manifest'] as Map<String, dynamic>?;
    // The JSON export has no manifest: nothing more to check.
    if (manifest == null) return;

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
    final rows = _readCsv(bytes);
    final existingById = await _localDatasource.getExistingTasksById();
    final projectIds = await _projectIdsByName();

    final updated = rows.where((r) => existingById.containsKey(r.id)).length;
    final newProjects = rows
        .map((r) => r.project.toLowerCase())
        .where((name) => name.isNotEmpty && !projectIds.containsKey(name))
        .toSet()
        .length;

    return ImportPreview(
      newTaskCount: rows.length - updated,
      updatedTaskCount: updated,
      skippedTaskCount: 0,
      newProjectCount: newProjects,
      totalTasksInFile: rows.length,
      totalProjectsInFile: rows
          .map((r) => r.project.toLowerCase())
          .where((n) => n.isNotEmpty)
          .toSet()
          .length,
      hasSettings: false,
      requiresPassword: false,
      filePath: filePath,
      warningMessage: rows.isEmpty
          ? 'No tasks found in the file.'
          : 'CSV keeps only the title, status, priority, category, project '
              'and due date. Subtasks, reminders and notes are not included.',
    );
  }

  Future<void> _executeCsvImport(
    Uint8List bytes,
    RestoreStrategy strategy,
  ) async {
    final rows = _readCsv(bytes);
    if (rows.isEmpty) return;

    final existingById = await _localDatasource.getExistingTasksById();
    final projectIds = await _projectIdsByName();
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;

    for (final r in rows) {
      final existing = r.id == null ? null : existingById[r.id];
      if (existing != null && strategy == RestoreStrategy.merge) continue;

      var projectId = AppConstants.inboxProjectId;
      final projectKey = r.project.toLowerCase();
      if (projectKey.isNotEmpty) {
        projectId = projectIds[projectKey] ??= await _createProject(r.project);
      }

      await _localDatasource.upsertTask({
        // Fields the CSV doesn't carry (subtasks, reminder, notes) are kept.
        if (existing != null) ...existing,
        if (existing == null) ...{
          'id': r.id ?? const Uuid().v4(),
          'created_at': (r.createdAt ?? now).millisecondsSinceEpoch,
          'subtasks': '[]',
          'recurrence_exceptions': '[]',
          'calendar_sync_state': 'noCalendarEvent',
          'is_recurring': 0,
          'is_occurrence': 0,
        },
        'title': r.title,
        'is_completed': r.isCompleted ? 1 : 0,
        'completed_at':
            r.isCompleted ? (existing?['completed_at'] as int? ?? nowMs) : null,
        'due_date': r.dueDate?.millisecondsSinceEpoch,
        'priority': r.priority,
        'category': r.category,
        'project_id': projectId,
        'last_modified': nowMs,
      });
    }
  }

  Future<Map<String, String>> _projectIdsByName() async {
    final projects = await _projectRepository.getProjects();
    return {for (final p in projects) p.name.toLowerCase(): p.id};
  }

  Future<String> _createProject(String name) async {
    final project = Project(
      id: const Uuid().v4(),
      name: name,
      createdAt: DateTime.now(),
      color: 0,
    );
    await _localDatasource.upsertProject(
      ProjectModel.fromEntity(project).toMap(),
    );
    return project.id;
  }

  /// Reads the CSV this app exports. Columns are found by their header, so
  /// a file edited in a spreadsheet still imports; without a header the
  /// export's column order is assumed.
  List<_CsvTask> _readCsv(Uint8List bytes) {
    var text = utf8.decode(bytes, allowMalformed: true);
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final rows = _parseCsv(text);
    if (rows.isEmpty) return const [];

    const names = [
      'id',
      'title',
      'completed',
      'priority',
      'category',
      'project',
      'due date',
      'created at',
    ];
    final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
    final hasHeader = header.contains('title');
    final column = {
      for (var i = 0; i < names.length; i++)
        names[i]: hasHeader ? header.indexOf(names[i]) : i,
    };

    String field(List<String> row, String name) {
      final i = column[name]!;
      return i >= 0 && i < row.length ? row[i].trim() : '';
    }

    final priorities = TaskPriority.values.map((p) => p.name).toSet();
    final categories = TaskCategory.values.map((c) => c.name).toSet();

    return [
      for (final row in hasHeader ? rows.skip(1) : rows)
        if (field(row, 'title').isNotEmpty)
          _CsvTask(
            id: field(row, 'id').isEmpty ? null : field(row, 'id'),
            title: field(row, 'title'),
            isCompleted: const {'yes', 'true', '1', 'да', 'x'}
                .contains(field(row, 'completed').toLowerCase()),
            priority: priorities.contains(field(row, 'priority').toLowerCase())
                ? field(row, 'priority').toLowerCase()
                : TaskPriority.none.name,
            category: categories.contains(field(row, 'category').toLowerCase())
                ? field(row, 'category').toLowerCase()
                : TaskCategory.other.name,
            project: field(row, 'project'),
            dueDate: DateTime.tryParse(field(row, 'due date')),
            createdAt: DateTime.tryParse(field(row, 'created at')),
          ),
    ];
  }

  /// RFC 4180: quoted fields may hold commas, quotes and line breaks.
  List<List<String>> _parseCsv(String text) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;

    void endRow() {
      row.add(field.toString());
      field.clear();
      if (row.any((f) => f.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    }

    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (inQuotes) {
        if (c == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(c);
        }
      } else if (c == '"') {
        inQuotes = true;
      } else if (c == ',') {
        row.add(field.toString());
        field.clear();
      } else if (c == '\n') {
        endRow();
      } else if (c != '\r') {
        field.write(c);
      }
    }
    endRow();
    return rows;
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

class _CsvTask {
  const _CsvTask({
    required this.id,
    required this.title,
    required this.isCompleted,
    required this.priority,
    required this.category,
    required this.project,
    required this.dueDate,
    required this.createdAt,
  });

  final String? id;
  final String title;
  final bool isCompleted;
  final String priority;
  final String category;
  final String project;
  final DateTime? dueDate;
  final DateTime? createdAt;
}
