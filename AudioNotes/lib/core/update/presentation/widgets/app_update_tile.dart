import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../app_update_controller.dart';
import '../../app_update_service.dart';

/// Asks whether to download [update], showing what is new.
Future<bool> confirmUpdate(
    BuildContext context, AppUpdateManifest update) async {
  final download = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(tr('Version {0} is available', {'0': update.versionName})),
      content: Text(
        switch (update.notes(russian: L10n.isRussian)) {
          '' => tr('Download and install this update?'),
          final notes => notes,
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr('Later')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(tr('Download')),
        ),
      ],
    ),
  );
  return download ?? false;
}

/// Checks for, downloads and installs updates. The work itself lives in
/// [appUpdateProvider], so it goes on after Settings is closed.
class AppUpdateTile extends ConsumerWidget {
  const AppUpdateTile({super.key});

  Future<void> _onPressed(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(appUpdateProvider.notifier);
    if (ref.read(appUpdateProvider).apk != null) {
      await controller.install();
      return;
    }
    final update = await controller.check();
    if (update == null || !context.mounted) return;
    if (await confirmUpdate(context, update)) {
      unawaited(controller.download(update));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final update = ref.watch(appUpdateProvider);
    final downloading = update.phase == UpdatePhase.downloading;
    return Column(
      children: [
        ListTile(
          leading: Icon(Icons.system_update_alt_rounded, color: colors.primary),
          title: Text(tr('App updates')),
          subtitle: Text(
            update.status ?? tr('Check for a newer version'),
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          ),
          trailing: update.busy && !downloading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : FilledButton.tonal(
                  onPressed:
                      update.busy ? null : () => _onPressed(context, ref),
                  child: Text(
                    update.apk == null ? tr('Check') : tr('Install update'),
                  ),
                ),
        ),
        if (downloading)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: LinearProgressIndicator(value: update.progress),
          ),
      ],
    );
  }
}
