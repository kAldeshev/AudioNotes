import 'dart:typed_data';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';

class DriveFileEntry {
  const DriveFileEntry({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int sizeBytes;
  final DateTime createdAt;
}

class DriveService {
  DriveService(this._googleSignIn);

  final GoogleSignIn _googleSignIn;
  SharedPreferences? _prefs;

  Future<SharedPreferences> get _sharedPrefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<drive.DriveApi?> _getApi() async {
    final client = await _googleSignIn.authenticatedClient();
    if (client == null) return null;
    return drive.DriveApi(client);
  }

  Future<String?> ensureFolder(
    drive.DriveApi api,
    String name, {
    String? parentId,
    required String prefKey,
  }) async {
    final prefs = await _sharedPrefs;
    final cached = prefs.getString(prefKey);
    if (cached != null) return cached;

    try {
      final parentClause =
          parentId != null ? " and '$parentId' in parents" : '';
      final query =
          "mimeType='application/vnd.google-apps.folder' and name='$name' and trashed=false$parentClause";
      final list = await api.files.list(q: query, $fields: 'files(id)');

      if (list.files?.isNotEmpty ?? false) {
        final id = list.files!.first.id!;
        await prefs.setString(prefKey, id);
        return id;
      }

      final folder = drive.File()
        ..name = name
        ..mimeType = 'application/vnd.google-apps.folder';
      if (parentId != null) folder.parents = [parentId];

      final created = await api.files.create(folder, $fields: 'id');
      if (created.id != null) {
        await prefs.setString(prefKey, created.id!);
      }
      return created.id;
    } catch (_) {
      return null;
    }
  }

  Future<String?> ensureRootFolder() async {
    final api = await _getApi();
    if (api == null) return null;
    return ensureFolder(
      api,
      AppConstants.driveFolderRoot,
      prefKey: AppConstants.driveRootFolderIdKey,
    );
  }

  Future<String?> ensureBackupsFolder() async {
    final rootId = await ensureRootFolder();
    if (rootId == null) return null;
    final api = await _getApi();
    if (api == null) return null;
    return ensureFolder(
      api,
      AppConstants.driveFolderBackups,
      parentId: rootId,
      prefKey: AppConstants.driveBackupsFolderIdKey,
    );
  }

  Future<String?> ensureExportsFolder() async {
    final rootId = await ensureRootFolder();
    if (rootId == null) return null;
    final api = await _getApi();
    if (api == null) return null;
    return ensureFolder(
      api,
      AppConstants.driveFolderExports,
      parentId: rootId,
      prefKey: AppConstants.driveExportsFolderIdKey,
    );
  }

  Future<String?> uploadFile(
    Uint8List bytes,
    String filename,
    String folderId, {
    String mimeType = 'application/octet-stream',
  }) async {
    final api = await _getApi();
    if (api == null) return null;

    try {
      final media = drive.Media(
        Stream<List<int>>.fromIterable([bytes]),
        bytes.length,
        contentType: mimeType,
      );
      final fileMeta = drive.File()
        ..name = filename
        ..parents = [folderId];

      final created = await api.files.create(
        fileMeta,
        uploadMedia: media,
        $fields: 'id',
      );
      return created.id;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> downloadFile(String fileId) async {
    final api = await _getApi();
    if (api == null) return null;

    try {
      final response = await api.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      );
      if (response is! drive.Media) return null;

      final allBytes = <int>[];
      await for (final chunk in response.stream) {
        allBytes.addAll(chunk);
      }
      return Uint8List.fromList(allBytes);
    } catch (_) {
      return null;
    }
  }

  Future<List<DriveFileEntry>> listFiles(String folderId) async {
    final api = await _getApi();
    if (api == null) return [];

    try {
      final result = await api.files.list(
        q: "'$folderId' in parents and trashed=false",
        $fields: 'files(id,name,size,createdTime)',
        orderBy: 'createdTime desc',
      );
      return (result.files ?? [])
          .where((f) => f.id != null && f.name != null)
          .map((f) => DriveFileEntry(
                id: f.id!,
                name: f.name!,
                sizeBytes: int.tryParse(f.size ?? '0') ?? 0,
                createdAt: f.createdTime ?? DateTime.now(),
              ))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> deleteFile(String fileId) async {
    final api = await _getApi();
    if (api == null) return;

    try {
      await api.files.delete(fileId);
    } on drive.DetailedApiRequestError catch (e) {
      if (e.status != 404 && e.status != 410) rethrow;
    } catch (_) {}
  }

  Future<void> enforceRetention(
    String folderId, {
    int keep = AppConstants.backupRetentionCount,
  }) async {
    final files = await listFiles(folderId);
    if (files.length <= keep) return;

    final toDelete = files.sublist(keep);
    for (final f in toDelete) {
      try {
        await deleteFile(f.id);
      } catch (_) {}
    }
  }
}
