import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/design/motion.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/update/app_update_controller.dart';
import '../../../../core/update/app_update_service.dart';
import '../../../../core/update/presentation/widgets/app_update_tile.dart';
import '../../../../core/update/update_reminder.dart';
import '../providers/providers.dart';

/// The newer version to offer on the task list, or null.
class AvailableUpdateNotifier extends StateNotifier<AppUpdateManifest?> {
  AvailableUpdateNotifier(this._prefs, this._check, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(null) {
    _run();
  }

  final SharedPreferences _prefs;
  final Future<AppUpdateManifest?> Function() _check;
  final DateTime Function() _now;

  Future<void> _run() async {
    try {
      final update = await _check();
      if (!mounted || update == null) return;
      final show = UpdateReminder.shouldShow(
        versionCode: update.versionCode,
        now: _now(),
        dismissedVersion: _prefs.getInt(AppConstants.updateDismissedVersionKey),
        dismissedAt: DateTime.tryParse(
          _prefs.getString(AppConstants.updateDismissedAtKey) ?? '',
        ),
      );
      if (show) state = update;
    } catch (_) {
      // A quiet check: no network or GitHub limits just mean no banner.
    }
  }

  Future<void> dismiss() async {
    final update = state;
    if (update == null) return;
    state = null;
    await _prefs.setInt(
      AppConstants.updateDismissedVersionKey,
      update.versionCode,
    );
    await _prefs.setString(
      AppConstants.updateDismissedAtKey,
      _now().toIso8601String(),
    );
  }
}

/// Checked once per app start.
final availableUpdateProvider =
    StateNotifierProvider<AvailableUpdateNotifier, AppUpdateManifest?>((ref) {
  return AvailableUpdateNotifier(
    ref.watch(sharedPreferencesProvider),
    () async {
      final info = await ref.read(packageInfoProvider.future);
      final service = AppUpdateService();
      try {
        return await service.checkForUpdate(
          currentBuild: int.tryParse(info.buildNumber) ?? 0,
          packageName: info.packageName,
        );
      } finally {
        service.dispose();
      }
    },
  );
});

/// A banner at the top of the task list. It offers a newer version and then
/// shows the download right in place, so it is always clear whether an
/// update is on its way. Swipe it away to be reminded in a week.
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(appUpdateProvider.select((s) => s.conflict), (_, conflict) {
      if (conflict != null) _showConflict(context, ref, conflict);
    });
    final offer = ref.watch(availableUpdateProvider);
    final progress = ref.watch(appUpdateProvider);
    final visible = progress.busy && progress.phase != UpdatePhase.checking ||
        offer != null;
    return AnimatedSize(
      duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.duration,
      curve: AppMotion.curve,
      alignment: Alignment.topCenter,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : _Banner(
              versionName: progress.versionName ?? offer?.versionName ?? '',
              state: progress,
              onDismiss: () =>
                  ref.read(availableUpdateProvider.notifier).dismiss(),
              onUpdate: () async {
                final controller = ref.read(appUpdateProvider.notifier);
                if (progress.apk != null) return controller.install();
                if (offer != null && await confirmUpdate(context, offer)) {
                  unawaited(controller.download(offer));
                }
              },
            ),
    );
  }

  Future<void> _showConflict(
    BuildContext context,
    WidgetRef ref,
    String message,
  ) async {
    ref.read(appUpdateProvider.notifier).conflictShown();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Update cannot be installed')),
        content: Text(
          '$message\n\n'
          '${tr('Android only accepts an update signed with the same key. ')}'
          '${tr('The downloaded APK is kept. Uninstalling the current app may erase its local tasks; export a backup first.')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.versionName,
    required this.state,
    required this.onDismiss,
    required this.onUpdate,
  });

  final String versionName;
  final AppUpdateState state;
  final VoidCallback onDismiss;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = scheme.onPrimaryContainer;
    final percent = ((state.progress ?? 0) * 100).floor();
    final (title, subtitle) = switch (state.phase) {
      UpdatePhase.downloading => (
          tr('Downloading version {0}… {1}%', {'0': versionName, '1': percent}),
          tr('You can keep working; it goes on in the background'),
        ),
      UpdatePhase.verifying => (tr('Verifying update…'), null),
      UpdatePhase.installing => (tr('Opening Android installer…'), null),
      _ when state.apk != null => (
          tr('Version {0} is downloaded', {'0': versionName}),
          null,
        ),
      _ => (tr('Version {0} is available', {'0': versionName}), null),
    };
    return Dismissible(
      key: ValueKey('update-$versionName'),
      direction:
          state.busy ? DismissDirection.none : DismissDirection.horizontal,
      onDismissed: (_) => onDismiss(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Material(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(14, 6, state.busy ? 14 : 4, 6),
                child: Row(
                  children: [
                    Icon(Icons.system_update_rounded, color: fg),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                color: fg,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle,
                                style: TextStyle(
                                  color: fg.withValues(alpha: 0.75),
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (state.busy)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: fg,
                        ),
                      )
                    else ...[
                      TextButton(
                        onPressed: onUpdate,
                        child: Text(
                          state.apk != null ? tr('Install') : tr('Update'),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        color: fg,
                        tooltip: tr('Remind me in a week'),
                        onPressed: onDismiss,
                      ),
                    ],
                  ],
                ),
              ),
              if (state.phase == UpdatePhase.downloading)
                LinearProgressIndicator(
                  value: state.progress,
                  minHeight: 3,
                  color: fg,
                  backgroundColor: fg.withValues(alpha: 0.15),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
