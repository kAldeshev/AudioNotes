import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/domain/entities/auth_status.dart';
import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/calendar/presentation/providers/calendar_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../notion_sync/presentation/providers/notion_providers.dart';
import '../providers/providers.dart';

enum SyncPhase { synced, syncing, offline, failed }

/// What the task list says about syncing with Notion and Google Calendar.
class SyncStatus {
  const SyncStatus(this.phase, {this.lastSyncedAt, this.errors = const []});

  final SyncPhase phase;

  /// When every connected service last finished without errors.
  final DateTime? lastSyncedAt;
  final List<String> errors;

  /// Null when nothing is set up to sync, so there is nothing to show.
  static SyncStatus? of({
    required bool notionActive,
    required bool notionSyncing,
    required DateTime? notionSyncedAt,
    required String? notionError,
    required bool calendarActive,
    required DateTime? calendarSyncedAt,
    required String? calendarError,
    required bool online,
    bool busy = false,
  }) {
    if (!notionActive && !calendarActive) return null;
    if (!online) return const SyncStatus(SyncPhase.offline);
    if (busy || (notionActive && notionSyncing)) {
      return const SyncStatus(SyncPhase.syncing);
    }
    final errors = [
      if (notionActive && notionError != null) 'Notion: $notionError',
      if (calendarActive && calendarError != null)
        'Google Calendar: $calendarError',
    ];
    if (errors.isNotEmpty) {
      return SyncStatus(SyncPhase.failed, errors: errors);
    }
    // The oldest of the services, so "synced" is true for all of them.
    final times = [
      if (notionActive) notionSyncedAt,
      if (calendarActive) calendarSyncedAt,
    ];
    final oldest = times.contains(null)
        ? null
        : times.cast<DateTime>().reduce((a, b) => a.isBefore(b) ? a : b);
    return SyncStatus(SyncPhase.synced, lastSyncedAt: oldest);
  }

  String label(DateTime now) => switch (phase) {
        SyncPhase.syncing => tr('Syncing…'),
        SyncPhase.offline => tr('Offline'),
        SyncPhase.failed => tr('Sync failed'),
        SyncPhase.synced => lastSyncedAt == null
            ? tr('Not synced yet')
            : tr('Synced {0}', {'0': _ago(now.difference(lastSyncedAt!))}),
      };

  static String _ago(Duration d) {
    if (d.inMinutes < 1) return tr('just now');
    if (d.inHours < 1) return tr('{0} min ago', {'0': d.inMinutes});
    if (d.inDays < 1) return tr('{0} h ago', {'0': d.inHours});
    return tr('{0} d ago', {'0': d.inDays});
  }
}

/// A small line under the project name: tap to sync now, or to see what
/// went wrong.
class SyncStatusIndicator extends ConsumerStatefulWidget {
  const SyncStatusIndicator({super.key});

  @override
  ConsumerState<SyncStatusIndicator> createState() =>
      _SyncStatusIndicatorState();
}

class _SyncStatusIndicatorState extends ConsumerState<SyncStatusIndicator> {
  bool _busy = false;

  /// Keeps "N min ago" current.
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notion = ref.watch(notionSyncProvider);
    final calendar = ref.watch(calendarSettingsProvider);
    final signedIn = ref.watch(
      authStateProvider.select((s) => s.status == AuthStatus.authenticated),
    );
    final online = ref.watch(connectivityProvider).valueOrNull ?? true;
    // The calendar keeps its result in preferences; a finished sync reloads
    // the tasks, which rebuilds this.
    ref.watch(tasksProvider.select((s) => s.tasks));
    final prefs = ref.watch(sharedPreferencesProvider);

    final status = SyncStatus.of(
      notionActive: notion.isConnected && notion.databases.isNotEmpty,
      notionSyncing: notion.isSyncing,
      notionSyncedAt: notion.lastSyncedAt,
      notionError: notion.errorMessage,
      calendarActive: signedIn && calendar.isSyncEnabled,
      calendarSyncedAt: DateTime.tryParse(
        prefs.getString(AppConstants.lastFullSyncKey) ?? '',
      ),
      calendarError: ref.read(calendarSyncServiceProvider).lastError,
      online: online,
      busy: _busy,
    );
    if (status == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final color = status.phase == SyncPhase.failed
        ? scheme.error
        : scheme.onSurface.withValues(alpha: 0.5);
    final icon = switch (status.phase) {
      SyncPhase.synced => Icons.cloud_done_outlined,
      SyncPhase.syncing => Icons.sync_rounded,
      SyncPhase.offline => Icons.cloud_off_outlined,
      SyncPhase.failed => Icons.error_outline_rounded,
    };
    final label = status.label(DateTime.now());

    return Semantics(
      button: true,
      label: tr('{0}. Tap to sync now.', {'0': label}),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: status.phase == SyncPhase.failed
            ? () => _showErrors(status.errors)
            : status.phase == SyncPhase.synced
                ? _syncNow
                : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: color,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _syncNow() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Future.wait([
        ref.read(notionSyncProvider.notifier).sync(),
        ref.read(tasksProvider.notifier).triggerCalendarSync(),
      ]);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showErrors(List<String> errors) async {
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Sync failed')),
        content: Text(errors.join('\n\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Close')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Try again')),
          ),
        ],
      ),
    );
    if (retry == true && mounted) await _syncNow();
  }
}
