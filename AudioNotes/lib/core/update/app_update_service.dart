import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class AppUpdateManifest {
  final int versionCode;
  final String versionName;
  final String packageName;
  final String apkAsset;
  final Uri apkUrl;
  final String sha256;
  /// Russian notes; old app versions read only this field.
  final String releaseNotes;
  final String releaseNotesEn;

  const AppUpdateManifest({
    required this.versionCode,
    required this.versionName,
    required this.packageName,
    required this.apkAsset,
    required this.apkUrl,
    required this.sha256,
    required this.releaseNotes,
    this.releaseNotesEn = '',
  });

  /// The notes in the app's language, falling back to the Russian text.
  String notes({required bool russian}) =>
      russian || releaseNotesEn.isEmpty ? releaseNotes : releaseNotesEn;

  factory AppUpdateManifest.fromMap(
    Map<String, dynamic> map, {
    required Uri apkUrl,
  }) {
    final versionCode = map['versionCode'];
    final versionName = map['versionName'];
    final packageName = map['packageName'];
    final apkAsset = map['apkAsset'];
    final sha256Value = map['sha256'];
    final releaseNotes = map['releaseNotes'] ?? '';
    final releaseNotesEn = map['releaseNotesEn'] ?? '';

    if (versionCode is! int ||
        versionName is! String ||
        packageName is! String ||
        apkAsset is! String ||
        sha256Value is! String ||
        releaseNotes is! String ||
        releaseNotesEn is! String) {
      throw const FormatException('Update information is incomplete.');
    }
    if (!RegExp(r'^[A-Za-z0-9._-]+\.apk$', caseSensitive: false)
        .hasMatch(apkAsset)) {
      throw const FormatException('APK asset name is invalid.');
    }
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256Value)) {
      throw const FormatException('Update checksum is invalid.');
    }

    return AppUpdateManifest(
      versionCode: versionCode,
      versionName: versionName,
      packageName: packageName,
      apkAsset: apkAsset,
      apkUrl: apkUrl,
      sha256: sha256Value.toLowerCase(),
      releaseNotes: releaseNotes,
      releaseNotesEn: releaseNotesEn,
    );
  }
}

class CachedAppUpdate {
  final AppUpdateManifest manifest;
  final File apk;

  const CachedAppUpdate({required this.manifest, required this.apk});
}

class AppUpdateService {
  static const _installerChannel = MethodChannel(
    'com.audionotes.audio_notes/app_updates',
  );
  static const _releaseRepository = 'kAldeshev/AudioNotes-Releases';
  static const _maxApkSize = 250 * 1024 * 1024;
  static const _githubHeaders = {
    'Accept': 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
    'User-Agent': 'AudioNotes-Android',
  };

  final http.Client _client;

  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();

  Future<AppUpdateManifest?> checkForUpdate({
    required int currentBuild,
    required String packageName,
  }) async {
    final releaseUri = Uri.https(
      'api.github.com',
      '/repos/$_releaseRepository/releases/latest',
    );
    final releaseResponse = await _client
        .get(releaseUri, headers: _githubHeaders)
        .timeout(const Duration(seconds: 30));
    if (releaseResponse.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Could not read the latest GitHub release.',
        uri: releaseUri,
      );
    }

    final releaseData = jsonDecode(utf8.decode(releaseResponse.bodyBytes));
    if (releaseData is! Map<String, dynamic> ||
        releaseData['assets'] is! List) {
      throw const FormatException('GitHub release data is invalid.');
    }

    final assets = (releaseData['assets'] as List)
        .whereType<Map<String, dynamic>>()
        .toList();
    final manifestAsset = _findAsset(assets, 'update.json');
    if (manifestAsset == null) {
      throw const FormatException('The release is missing update.json.');
    }

    final manifestUrl = _assetUrl(manifestAsset);
    final manifestResponse = await _client
        .get(manifestUrl)
        .timeout(const Duration(seconds: 30));
    if (manifestResponse.statusCode != HttpStatus.ok) {
      throw HttpException('Could not download update metadata.', uri: manifestUrl);
    }
    final manifestData = jsonDecode(utf8.decode(manifestResponse.bodyBytes));
    if (manifestData is! Map<String, dynamic>) {
      throw const FormatException('Update metadata is invalid.');
    }

    final apkAssetName = manifestData['apkAsset'];
    if (apkAssetName is! String) {
      throw const FormatException('APK asset name is missing.');
    }
    final apkAsset = _findAsset(assets, apkAssetName);
    if (apkAsset == null) {
      throw const FormatException('The APK is missing from the latest release.');
    }

    final update = AppUpdateManifest.fromMap(
      manifestData,
      apkUrl: _assetUrl(apkAsset),
    );
    if (update.packageName != packageName) {
      throw const FormatException(
        'This update is for a different app installation.',
      );
    }
    return update.versionCode > currentBuild ? update : null;
  }

  Map<String, dynamic>? _findAsset(
    List<Map<String, dynamic>> assets,
    String name,
  ) {
    for (final asset in assets) {
      if (asset['name'] == name) return asset;
    }
    return null;
  }

  Uri _assetUrl(Map<String, dynamic> asset) {
    final value = asset['browser_download_url'];
    if (value is! String) {
      throw const FormatException('GitHub release asset URL is missing.');
    }
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'github.com' ||
        !uri.path.startsWith('/$_releaseRepository/releases/download/')) {
      throw const FormatException('GitHub release asset URL is invalid.');
    }
    return uri;
  }

  Future<File> download(
    AppUpdateManifest update, {
    required void Function(double?) onProgress,
  }) async {
    final response = await _client
        .send(http.Request('GET', update.apkUrl))
        .timeout(const Duration(minutes: 3));
    if (response.statusCode != HttpStatus.ok) {
      await response.stream.drain<void>();
      throw HttpException('Update download failed.', uri: update.apkUrl);
    }
    if ((response.contentLength ?? 0) > _maxApkSize) {
      await response.stream.drain<void>();
      throw const HttpException('Update package is too large.');
    }

    final directory = await getApplicationSupportDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}audionotes_update.apk',
    );
    final partialFile = File('${file.path}.part');

    final sink = partialFile.openWrite();
    var received = 0;
    try {
      await for (final chunk
          in response.stream.timeout(const Duration(seconds: 60))) {
        received += chunk.length;
        if (received > _maxApkSize) {
          throw const HttpException('Update package is too large.');
        }
        sink.add(chunk);
        final total = response.contentLength ?? 0;
        onProgress(total > 0 ? received / total : null);
      }
      await sink.flush();
    } catch (_) {
      await sink.close();
      if (await partialFile.exists()) await partialFile.delete();
      rethrow;
    }
    await sink.close();
    onProgress(null);

    final checksum = await sha256.bind(partialFile.openRead()).first;
    if (checksum.toString() != update.sha256) {
      await partialFile.delete();
      throw const FormatException(
        'Downloaded update failed its integrity check.',
      );
    }

    if (await file.exists()) await file.delete();
    final savedFile = await partialFile.rename(file.path);
    final manifestFile = File(
      '${directory.path}${Platform.pathSeparator}audionotes_update.json',
    );
    final temporaryManifest = File('${manifestFile.path}.part');
    await temporaryManifest.writeAsString(
      jsonEncode({
        'versionCode': update.versionCode,
        'versionName': update.versionName,
        'packageName': update.packageName,
        'apkAsset': update.apkAsset,
        'apkUrl': update.apkUrl.toString(),
        'sha256': update.sha256,
        'releaseNotes': update.releaseNotes,
        'releaseNotesEn': update.releaseNotesEn,
      }),
      flush: true,
    );
    if (await manifestFile.exists()) await manifestFile.delete();
    await temporaryManifest.rename(manifestFile.path);
    return savedFile;
  }

  Future<CachedAppUpdate?> loadCachedUpdate({
    required String packageName,
    required int currentBuild,
  }) async {
    final directory = await getApplicationSupportDirectory();
    final apk = File(
      '${directory.path}${Platform.pathSeparator}audionotes_update.apk',
    );
    final manifestFile = File(
      '${directory.path}${Platform.pathSeparator}audionotes_update.json',
    );
    if (!await apk.exists() || !await manifestFile.exists()) return null;

    try {
      final data = jsonDecode(await manifestFile.readAsString());
      if (data is! Map<String, dynamic>) return null;
      final rawUrl = data['apkUrl'];
      if (rawUrl is! String) return null;
      final uri = Uri.tryParse(rawUrl);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host != 'github.com' ||
          !uri.path.startsWith('/$_releaseRepository/releases/download/')) {
        return null;
      }
      final update = AppUpdateManifest.fromMap(data, apkUrl: uri);
      if (update.packageName != packageName) return null;
      if (update.versionCode <= currentBuild) {
        await _deleteCachedUpdate(apk, manifestFile);
        return null;
      }

      final checksum = await sha256.bind(apk.openRead()).first;
      if (checksum.toString() != update.sha256) {
        await _deleteCachedUpdate(apk, manifestFile);
        return null;
      }
      return CachedAppUpdate(manifest: update, apk: apk);
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _deleteCachedUpdate(File apk, File manifest) async {
    if (await apk.exists()) await apk.delete();
    if (await manifest.exists()) await manifest.delete();
  }

  Future<bool> install(File apk) async {
    return await _installerChannel.invokeMethod<bool>(
          'installApk',
          {'path': apk.path},
        ) ??
        false;
  }

  void dispose() => _client.close();
}
