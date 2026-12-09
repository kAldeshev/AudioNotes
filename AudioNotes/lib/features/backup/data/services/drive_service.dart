import 'dart:io';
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

/// Why Google Drive refused, in words the user can act on.
class DriveException implements Exception {
  const DriveException(this.message, {this.needsPermission = false});

  final String message;

  /// Drive access was never granted or was revoked: asking again fixes it.
  final bool needsPermission;

  @override
  String toString() => message;
}

class DriveService {
  DriveService(this._googleSignIn);

  final GoogleSignIn _googleSignIn;
  SharedPreferences? _prefs;

  Future<SharedPreferences> get _sharedPrefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<drive.DriveApi> _getApi() async {
    // Right after launch the silent sign-in may not have finished yet.
    if (_googleSignIn.currentUser == null) {
      try {
        await _googleSignIn.signInSilently();
      } catch (_) {}
    }
    final client = await _googleSignIn.authenticatedClient();
    if (client == null) {
      throw const DriveException('Sign in with Google to use Drive backups.');
    }
    return drive.DriveApi(client);
  }

  /// Runs a Drive call and turns its failures into a [DriveException].
  Future<T> _call<T>(Future<T> Function(drive.DriveApi api) action) async {
    final api = await _getApi();
    try {
      return await action(api);
    } on drive.DetailedApiRequestError catch (e) {
      throw _explain(e);
    } on SocketException {
      throw const DriveException('No connection to Google Drive.');
    } on HttpException {
      throw const DriveException('No connection to Google Drive.');
    }
  }

  DriveException _explain(drive.DetailedApiRequestError e) {
    final reasons = e.errors.map((x) => x.reason).whereType<String>().toSet();
    final message = e.message ?? '';
    if (e.status == 401 ||
        reasons.contains('insufficientPermissions') ||
        reasons.contains('authError') ||
        message.contains('insufficient authentication scopes')) {
      return const DriveException(
        'No access to Google Drive. Tap "Create backup" and allow access.',
        needsPermission: true,
      );
    }
    if (reasons.contains('accessNotConfigured') ||
        message.contains('has not been used') ||
        message.contains('is disabled')) {
      return const DriveException(
          'Google Drive API is turned off for this app in Google Cloud.');
    }
    if (reasons.contains('storageQuotaExceeded')) {
      return const DriveException('Google Drive is full.');
    }
    return DriveException('Google Drive error ${e.status}: $message');
  }

  bool _isGone(Object e) =>
      e is drive.DetailedApiRequestError &&
      (e.status == 404 || e.status == 410);

  Future<String> ensureFolder(
    String name, {
    String? parentId,
    required String prefKey,
  }) async {
    final prefs = await _sharedPrefs;
    final cached = prefs.getString(prefKey);
    if (cached != null) {
      // The folder may have been deleted in Drive since it was cached.
      final alive = await _call((api) async {
        try {
          final f = await api.files.get(cached, $fields: 'id,trashed');
          return f is drive.File && f.trashed != true;
        } catch (e) {
          if (_isGone(e)) return false;
          rethrow;
        }
      });
      if (alive) return cached;
      await prefs.remove(prefKey);
    }

    return _call((api) async {
      final parentClause =
          parentId != null ? " and '$parentId' in parents" : '';
      final query = "mimeType='application/vnd.google-apps.folder' "
          "and name='$name' and trashed=false$parentClause";
      final list = await api.files.list(q: query, $fields: 'files(id)');

      final existing = list.files?.firstOrNull?.id;
      if (existing != null) {
        await prefs.setString(prefKey, existing);
        return existing;
      }

      final folder = drive.File()
        ..name = name
        ..mimeType = 'application/vnd.google-apps.folder';
      if (parentId != null) folder.parents = [parentId];

      final created = await api.files.create(folder, $fields: 'id');
      final id = created.id;
      if (id == null) {
        throw const DriveException('Google Drive did not create the folder.');
      }
      await prefs.setString(prefKey, id);
      return id;
    });
  }

  Future<String> ensureRootFolder() => ensureFolder(
        AppConstants.driveFolderRoot,
        prefKey: AppConstants.driveRootFolderIdKey,
      );

  Future<String> ensureBackupsFolder() async {
    final rootId = await ensureRootFolder();
    return ensureFolder(
      AppConstants.driveFolderBackups,
      parentId: rootId,
      prefKey: AppConstants.driveBackupsFolderIdKey,
    );
  }

  Future<String> ensureExportsFolder() async {
    final rootId = await ensureRootFolder();
    return ensureFolder(
      AppConstants.driveFolderExports,
      parentId: rootId,
      prefKey: AppConstants.driveExportsFolderIdKey,
    );
  }

  Future<String> uploadFile(
    Uint8List bytes,
    String filename,
    String folderId, {
    String mimeType = 'application/octet-stream',
  }) {
    return _call((api) async {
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
      final id = created.id;
      if (id == null) {
        throw const DriveException('Upload to Google Drive failed.');
      }
      return id;
    });
  }

  Future<Uint8List> downloadFile(String fileId) {
    return _call((api) async {
      final response = await api.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      );
      if (response is! drive.Media) {
        throw const DriveException('Failed to download backup from Drive.');
      }

      final allBytes = <int>[];
      await for (final chunk in response.stream) {
        allBytes.addAll(chunk);
      }
      return Uint8List.fromList(allBytes);
    });
  }

  Future<List<DriveFileEntry>> listFiles(String folderId) {
    return _call((api) async {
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
    });
  }

  Future<void> deleteFile(String fileId) {
    return _call((api) async {
      try {
        await api.files.delete(fileId);
      } catch (e) {
        if (!_isGone(e)) rethrow;
      }
    });
  }

  Future<void> enforceRetention(
    String folderId, {
    int keep = AppConstants.backupRetentionCount,
  }) async {
    final files = await listFiles(folderId);
    if (files.length <= keep) return;

    for (final f in files.sublist(keep)) {
      try {
        await deleteFile(f.id);
      } catch (_) {}
    }
  }
}
