import 'dart:async';
import 'dart:io';

import 'package:audio_notes/core/update/app_update_controller.dart';
import 'package:audio_notes/core/update/app_update_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _update = AppUpdateManifest(
  versionCode: 99,
  versionName: '9.9.9',
  packageName: 'p',
  apkAsset: 'app-release.apk',
  apkUrl: Uri.parse('https://github.com/a/b/releases/download/v9/app.apk'),
  sha256: 'a' * 64,
  releaseNotes: '',
);

class _FakeService extends AppUpdateService {
  final finish = Completer<File>();
  void Function(double?)? report;
  final installed = <File>[];

  @override
  Future<CachedAppUpdate?> loadCachedUpdate({
    required String packageName,
    required int currentBuild,
  }) async =>
      null;

  @override
  Future<File> download(
    AppUpdateManifest update, {
    required void Function(double?) onProgress,
  }) {
    report = onProgress;
    return finish.future;
  }

  @override
  Future<bool> install(File apk) async {
    installed.add(apk);
    return true;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  Future<Installation> app() async => (build: 1, package: 'p');

  test('a download reports progress and installs when done', () async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final service = _FakeService();
    final controller = AppUpdateController(app, service: service);

    final done = controller.download(_update);
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.phase, UpdatePhase.downloading);
    service.report!(0.42);
    expect(controller.state.progress, 0.42);
    expect(controller.state.status, contains('42%'));

    final apk = File('update.apk');
    service.finish.complete(apk);
    await done;
    expect(service.installed, [apk]);
    expect(controller.state.apk, apk);
    expect(controller.state.busy, isFalse);
    controller.dispose();
  });

  test('a download finished in the background installs on return', () async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final service = _FakeService();
    final controller = AppUpdateController(app, service: service);

    final done = controller.download(_update);
    final apk = File('update.apk');
    service.finish.complete(apk);
    await done;
    expect(service.installed, isEmpty);
    expect(controller.state.phase, UpdatePhase.ready);

    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(service.installed, [apk]);
    controller.dispose();
  });
}
