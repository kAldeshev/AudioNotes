import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/design/motion.dart';
import '../../../../core/l10n/l10n.dart';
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

  /// Hides the banner without the week-long pause, e.g. once the update
  /// sheet is open.
  void hide() => state = null;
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

/// A banner at the top of the task list. Swipe it away to be reminded in a
/// week.
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(availableUpdateProvider);
    return AnimatedSize(
      duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.duration,
      curve: AppMotion.curve,
      alignment: Alignment.topCenter,
      child: update == null
          ? const SizedBox(width: double.infinity)
          : _Banner(
              update: update,
              onDismiss: () =>
                  ref.read(availableUpdateProvider.notifier).dismiss(),
              onUpdate: () => _openUpdate(context, ref),
            ),
    );
  }

  Future<void> _openUpdate(BuildContext context, WidgetRef ref) async {
    final info = await ref.read(packageInfoProvider.future);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.sheet,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
          child: AppUpdateTile(
            currentBuild: int.tryParse(info.buildNumber) ?? 0,
            packageName: info.packageName,
            checkOnOpen: true,
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.update,
    required this.onDismiss,
    required this.onUpdate,
  });

  final AppUpdateManifest update;
  final VoidCallback onDismiss;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey('update-${update.versionCode}'),
      onDismissed: (_) => onDismiss(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Material(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
            child: Row(
              children: [
                Icon(
                  Icons.system_update_rounded,
                  color: scheme.onPrimaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('Version {0} is available', {'0': update.versionName}),
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onUpdate,
                  child: Text(tr('Update')),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  color: scheme.onPrimaryContainer,
                  tooltip: tr('Remind me in a week'),
                  onPressed: onDismiss,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
