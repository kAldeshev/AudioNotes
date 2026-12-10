import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/presentation/providers/auth_providers.dart';
import '../l10n/l10n.dart';
import 'app_update_service.dart';
import 'update_notification.dart';

enum UpdatePhase { idle, checking, downloading, verifying, ready, installing }

/// Where the in-app update stands.
class AppUpdateState {
  const AppUpdateState({
    this.phase = UpdatePhase.idle,
    this.progress,
    this.apk,
    this.versionName,
    this.status,
    this.conflict,
  });

  final UpdatePhase phase;

  /// 0–1 while downloading, when the size is known.
  final double? progress;

  /// The downloaded package, checked and ready to install.
  final File? apk;
  final String? versionName;

  /// One line about the last step, for the settings tile.
  final String? status;

  /// Set when Android refuses the update because of a different signing key.
  final String? conflict;

  bool get busy => switch (phase) {
        UpdatePhase.idle || UpdatePhase.ready => false,
        _ => true,
      };

  AppUpdateState copyWith({
    UpdatePhase? phase,
    double? Function()? progress,
    File? apk,
    String? versionName,
    String? status,
    String? Function()? conflict,
  }) =>
      AppUpdateState(
        phase: phase ?? this.phase,
        progress: progress == null ? this.progress : progress(),
        apk: apk ?? this.apk,
        versionName: versionName ?? this.versionName,
        status: status ?? this.status,
        conflict: conflict == null ? this.conflict : conflict(),
      );
}

typedef Installation = ({int build, String package});

/// Checks, downloads and installs updates for the whole app run, so a
/// download keeps going when the screen that started it closes. While it
/// runs, a foreground-service notification keeps it alive in the background
/// too; the installer opens once the app is back in front.
class AppUpdateController extends StateNotifier<AppUpdateState>
    with WidgetsBindingObserver {
  AppUpdateController(
    this._installation, {
    AppUpdateService? service,
    UpdateNotification notification = const UpdateNotification(),
  })  : _service = service ?? AppUpdateService(),
        _notification = notification,
        super(const AppUpdateState()) {
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  final Future<Installation> Function() _installation;
  final AppUpdateService _service;
  final UpdateNotification _notification;

  /// The download finished in the background; install on return.
  bool _installOnResume = false;

  static bool get _inFront =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  Future<void> _restore() async {
    try {
      final app = await _installation();
      final cached = await _service.loadCachedUpdate(
        packageName: app.package,
        currentBuild: app.build,
      );
      if (!mounted || cached == null || state.busy) return;
      state = AppUpdateState(
        phase: UpdatePhase.ready,
        apk: cached.apk,
        versionName: cached.manifest.versionName,
        status: tr('Version {0} downloaded. Ready to install.',
            {'0': cached.manifest.versionName}),
      );
    } catch (_) {
      // A missing or invalid cached package should not block update checks.
    }
  }

  /// The newer version, or null when this one is the latest.
  Future<AppUpdateManifest?> check() async {
    if (state.busy) return null;
    state = state.copyWith(
      phase: UpdatePhase.checking,
      status: tr('Checking for updates…'),
    );
    try {
      final app = await _installation();
      final update = await _service.checkForUpdate(
        currentBuild: app.build,
        packageName: app.package,
      );
      if (!mounted) return null;
      state = state.copyWith(
        phase: UpdatePhase.idle,
        status: update == null
            ? tr('You’re using the latest version.')
            : tr('Version {0} is available', {'0': update.versionName}),
      );
      return update;
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
          phase: UpdatePhase.idle,
          status: tr(
              'Update check failed. Check your connection and GitHub Releases setup.'),
        );
      }
      return null;
    }
  }

  /// Downloads [update] and opens the installer when the app is in front.
  Future<void> download(AppUpdateManifest update) async {
    if (state.busy) return;
    final title = tr('Downloading AudioNotes {0}', {'0': update.versionName});
    state = AppUpdateState(
      phase: UpdatePhase.downloading,
      progress: 0,
      versionName: update.versionName,
      status: _downloadingStatus(0),
    );
    await _notification.start(title);

    var shownPercent = -1;
    var notifiedAt = DateTime(0);
    try {
      final apk = await _service.download(
        update,
        onProgress: (progress) {
          if (!mounted) return;
          if (progress == null) {
            state = state.copyWith(
              phase: UpdatePhase.verifying,
              progress: () => null,
              status: tr('Verifying update…'),
            );
            return;
          }
          final percent = (progress * 100).floor();
          if (percent == shownPercent) return;
          shownPercent = percent;
          state = state.copyWith(
            progress: () => progress,
            status: _downloadingStatus(percent),
          );
          // Android drops notifications that update too often.
          final now = DateTime.now();
          if (now.difference(notifiedAt) > const Duration(milliseconds: 700)) {
            notifiedAt = now;
            _notification.progress(title, percent);
          }
        },
      );
      if (!mounted) return;
      state = state.copyWith(
        phase: UpdatePhase.ready,
        progress: () => null,
        apk: apk,
        status: tr('Version {0} downloaded. Ready to install.',
            {'0': update.versionName}),
      );
      if (_inFront) {
        await _notification.clear();
        await install();
      } else {
        _installOnResume = true;
        await _notification.ready(
          tr('AudioNotes {0} is downloaded', {'0': update.versionName}),
          tr('Tap to install the update'),
        );
      }
    } catch (_) {
      await _notification.clear();
      if (mounted) {
        state = state.copyWith(
          phase: UpdatePhase.idle,
          progress: () => null,
          status: tr('Download failed. Check your connection and try again.'),
        );
      }
    }
  }

  String _downloadingStatus(int percent) => tr(
        'Downloading update… {0}%. You can keep using the app.',
        {'0': percent},
      );

  /// Opens the Android installer for the downloaded package.
  Future<void> install() async {
    final apk = state.apk;
    if (apk == null || state.busy) return;
    state = state.copyWith(
      phase: UpdatePhase.installing,
      status: tr('Opening Android installer…'),
    );
    String status;
    String? conflict;
    try {
      final launched = await _service.install(apk);
      status = launched
          ? tr('Android installer opened.')
          : tr('Allow installs from AudioNotes, then tap Install update.');
    } on PlatformException catch (error) {
      status = switch (error.code) {
        'signature_mismatch' =>
          tr('APK saved, but Android found a signing-key conflict.'),
        'package_mismatch' =>
          tr('Downloaded APK belongs to a different app package.'),
        _ => tr('APK is saved. Tap Install update to try again.'),
      };
      if (error.code == 'signature_mismatch') {
        conflict = error.message ??
            tr('The installed app and update use different signing keys.');
      }
    } catch (_) {
      status = tr('APK is saved. Tap Install update to try again.');
    }
    if (!mounted) return;
    state = state.copyWith(
      phase: UpdatePhase.ready,
      status: status,
      conflict: () => conflict,
    );
  }

  /// The signing-key conflict has been shown.
  void conflictShown() => state = state.copyWith(conflict: () => null);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // [state] here is the app's lifecycle, not this notifier's state.
    if (state != AppLifecycleState.resumed || !_installOnResume) return;
    _installOnResume = false;
    unawaited(_notification.clear());
    unawaited(install());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _service.dispose();
    super.dispose();
  }
}

/// Lives for the whole app run; the task list and Settings both show it.
final appUpdateProvider =
    StateNotifierProvider<AppUpdateController, AppUpdateState>((ref) {
  return AppUpdateController(() async {
    final info = await ref.read(packageInfoProvider.future);
    return (
      build: int.tryParse(info.buildNumber) ?? 0,
      package: info.packageName,
    );
  });
});
