import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class AppUpdateManifest {
  final int versionCode;
  final String versionName;
  final String packageName;
  final String driveFileId;
  final String sha256;
  final String releaseNotes;

  Uri get apkUrl => Uri.https(
        'drive.google.com',
        '/uc',
        {'export': 'download', 'id': driveFileId},
      );

  const AppUpdateManifest({
    required this.versionCode,
    required this.versionName,
    required this.packageName,
    required this.driveFileId,
    required this.sha256,
    required this.releaseNotes,
  });

  factory AppUpdateManifest.fromMap(Map<String, dynamic> map) {
    final versionCode = map['versionCode'];
    final versionName = map['versionName'];
    final packageName = map['packageName'];
    final driveFileId = map['driveFileId'];
    final sha256Value = map['sha256'];
    final releaseNotes = map['releaseNotes'] ?? '';

    if (versionCode is! int ||
        versionName is! String ||
        packageName is! String ||
        driveFileId is! String ||
        sha256Value is! String ||
        releaseNotes is! String) {
      throw const FormatException('Update information is incomplete.');
    }

    if (!RegExp(r'^[A-Za-z0-9_-]{10,200}$').hasMatch(driveFileId)) {
      throw const FormatException('Google Drive file ID is invalid.');
    }
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256Value)) {
      throw const FormatException('Update checksum is invalid.');
    }

    return AppUpdateManifest(
      versionCode: versionCode,
      versionName: versionName,
      packageName: packageName,
      driveFileId: driveFileId,
      sha256: sha256Value.toLowerCase(),
      releaseNotes: releaseNotes,
    );
  }
}

class AppUpdateService {
  static const _installerChannel = MethodChannel(
    'com.audionotes.audio_notes/app_updates',
  );
  static const _maxApkSize = 250 * 1024 * 1024;

  final http.Client _client;

  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();

  Future<AppUpdateManifest?> checkForUpdate({
    required int currentBuild,
    required String packageName,
  }) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('app_updates')
        .doc('android')
        .get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;

    final update = AppUpdateManifest.fromMap(data);
    if (update.packageName != packageName) {
      throw const FormatException(
        'This update is for a different app installation.',
      );
    }
    return update.versionCode > currentBuild ? update : null;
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

    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}audionotes_update.apk',
    );
    if (await file.exists()) await file.delete();

    final sink = file.openWrite();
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
      if (await file.exists()) await file.delete();
      rethrow;
    }
    await sink.close();

    final checksum = await sha256.bind(file.openRead()).first;
    if (checksum.toString() != update.sha256) {
      await file.delete();
      throw const FormatException(
        'Downloaded update failed its integrity check.',
      );
    }
    return file;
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
).hasMatch(driveFileId)) {
      throw const FormatException('Google Drive file ID is invalid.');
    }
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256Value)) {
      throw const FormatException('Update checksum is invalid.');
    }

    return AppUpdateManifest(
      versionCode: versionCode,
      versionName: versionName,
      packageName: packageName,
      apkUrl: apkUrl,
      sha256: sha256Value.toLowerCase(),
      releaseNotes: releaseNotes,
    );
  }
}

class AppUpdateService {
  static const _installerChannel = MethodChannel(
    'com.audionotes.audio_notes/app_updates',
  );
  static const _maxApkSize = 250 * 1024 * 1024;

  final http.Client _client;

  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();

  Future<AppUpdateManifest?> checkForUpdate({
    required int currentBuild,
    required String packageName,
  }) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('app_updates')
        .doc('android')
        .get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;

    final update = AppUpdateManifest.fromMap(data);
    if (update.packageName != packageName) {
      throw const FormatException(
        'This update is for a different app installation.',
      );
    }
    return update.versionCode > currentBuild ? update : null;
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

    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}audionotes_update.apk',
    );
    if (await file.exists()) await file.delete();

    final sink = file.openWrite();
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
      if (await file.exists()) await file.delete();
      rethrow;
    }
    await sink.close();

    final checksum = await sha256.bind(file.openRead()).first;
    if (checksum.toString() != update.sha256) {
      await file.delete();
      throw const FormatException(
        'Downloaded update failed its integrity check.',
      );
    }
    return file;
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

