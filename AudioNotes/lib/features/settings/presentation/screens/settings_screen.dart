import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/domain/entities/auth_status.dart';
import '../../../../core/auth/presentation/notifiers/language_notifier.dart';
import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/auth/presentation/state/auth_state.dart';
import '../../../../core/calendar/domain/entities/sync_mode.dart';
import '../../../../core/calendar/presentation/providers/calendar_providers.dart';
import '../../../../core/calendar/presentation/state/calendar_settings_state.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/update/presentation/widgets/app_update_tile.dart';
import '../../../ai_insights/domain/entities/ai_settings.dart';
import '../../../ai_insights/presentation/providers/ai_insights_providers.dart';
import '../../../ai_insights/presentation/screens/ai_history_screen.dart';
import '../../../backup/presentation/providers/backup_providers.dart';
import '../../../backup/presentation/screens/backup_screen.dart';
import '../../../backup/presentation/state/backup_state.dart';
import '../../../notion_sync/presentation/widgets/notion_settings_section.dart';
import '../../../tasks/domain/entities/persistent_reminders.dart';
import '../../../tasks/presentation/providers/providers.dart';
import '../../../tutorial/presentation/tutorial_overlay.dart';
import '../../../tutorial/presentation/tutorial_progress.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // Targets of the guided tour.
  final _calendarKey = GlobalKey();
  final _backupKey = GlobalKey();
  final _notionKey = GlobalKey();
  final _aiKey = GlobalKey();
  final _tourKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Future<void>.delayed(
        const Duration(milliseconds: 500),
        _maybeShowTutorial,
      ),
    );
  }

  /// Ends the tour that started on the task list.
  Future<void> _maybeShowTutorial() async {
    final progress = ref.read(tutorialProgressProvider);
    if (!mounted ||
        progress.stage < TutorialProgress.mainStages ||
        progress.settingsDone) {
      return;
    }
    await showTutorial(context, [
      TutorialStep(
        target: _calendarKey,
        title: tr('Google Calendar'),
        text: tr('Turn this on to put tasks with a due date or reminder into '
            'the "Voice ToDo" calendar. Sync now shows what went wrong, if '
            'anything.'),
      ),
      TutorialStep(
        target: _backupKey,
        title: tr('Backups'),
        text: tr('Save your tasks to Google Drive and restore them on a new '
            'phone.'),
      ),
      TutorialStep(
        target: _notionKey,
        title: tr('Notion'),
        text: tr('Connect Notion and choose a database for each project. '
            'Statuses, priorities and people then come from it, and changes '
            'sync both ways.'),
      ),
      TutorialStep(
        target: _aiKey,
        title: tr('Voice understanding'),
        text: tr('Add an OpenAI, Anthropic or free NVIDIA key here. Without '
            'it, a voice task '
            'keeps only its text: dates, priority and project are not '
            'picked up.'),
      ),
      TutorialStep(
        target: _tourKey,
        title: tr('See the tour again'),
        text: tr('Start the tour from the beginning here whenever you like.'),
      ),
    ]);
    await progress.finishSettings();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authState = ref.watch(authStateProvider);
    final themeMode = ref.watch(themeModeProvider);
    final language = ref.watch(languageProvider);
    final calendarSettings = ref.watch(calendarSettingsProvider);
    final backupState = ref.watch(backupProvider);

    ref.listen<AuthState>(authStateProvider, (_, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            action: SnackBarAction(
              label: 'OK',
              onPressed: () =>
                  ref.read(authStateProvider.notifier).clearError(),
            ),
          ),
        );
      }
    });

    ref.listen<CalendarSettingsState>(calendarSettingsProvider, (_, next) {
      if (next.errorMessage != null) {
        ref.read(calendarSettingsProvider.notifier).clearError();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.errorMessage!)),
        );
      }
    });

    ref.listen<BackupState>(backupProvider, (_, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.errorMessage!)),
        );
        ref.read(backupProvider.notifier).clearMessages();
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Settings'), style: theme.textTheme.titleLarge),
      ),
      // Not a lazy list: the tour needs every section built to scroll to it.
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSectionHeader(theme, tr('Account')),
            _group(_buildAccountSection(context, ref, authState, theme)),
            _buildSectionHeader(theme, tr('Appearance')),
            _group(_buildThemeSection(ref, themeMode, theme)),
            _buildSectionHeader(theme, tr('Language')),
            _group(_buildLanguageSection(ref, language, theme)),
            _buildSectionHeader(theme, tr('Ways to add tasks')),
            _group(_buildInputMethodsSection(ref, theme)),
            _buildSectionHeader(theme, tr('Reminders')),
            _group(_buildRemindersSection(context, ref, theme)),
            if (authState.status == AuthStatus.authenticated) ...[
              _buildSectionHeader(theme, tr('Calendar Sync')),
              KeyedSubtree(
                key: _calendarKey,
                child: _group(_buildCalendarSection(
                    context, ref, calendarSettings, theme)),
              ),
              _buildSectionHeader(theme, tr('Backup & Restore')),
              KeyedSubtree(
                key: _backupKey,
                child: _group(_buildBackupSection(context, backupState, theme)),
              ),
            ],
            _buildSectionHeader(theme, tr('Notion')),
            KeyedSubtree(
              key: _notionKey,
              child: _group(const NotionSettingsSection()),
            ),
            _buildSectionHeader(theme, tr('AI Insights')),
            KeyedSubtree(
              key: _aiKey,
              child: _group(const _AIInsightsSection()),
            ),
            _buildSectionHeader(theme, tr('Home Screen Widget')),
            _group(_buildWidgetSection(ref, theme)),
            _buildSectionHeader(theme, tr('About')),
            _group(_buildAboutSection(context, ref, theme)),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurfaceVariant,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  /// A section as one rounded group on the grouped background.
  Widget _group(Widget child) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: child,
        ),
      ),
    );
  }

  Widget _buildAccountSection(
    BuildContext context,
    WidgetRef ref,
    AuthState authState,
    ThemeData theme,
  ) {
    if (authState.status == AuthStatus.authenticated &&
        authState.user != null) {
      final user = authState.user!;
      return Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              radius: 22,
              backgroundImage:
                  user.photoUrl != null ? NetworkImage(user.photoUrl!) : null,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: user.photoUrl == null
                  ? Text(
                      user.displayName.isNotEmpty
                          ? user.displayName[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : null,
            ),
            title: Text(
              user.displayName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              user.email,
              style: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => ref.read(authStateProvider.notifier).signOut(),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(tr('Sign out')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                  side: BorderSide(
                      color: theme.colorScheme.error.withValues(alpha: 0.4)),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Offline / unauthenticated
    return Column(
      children: [
        ListTile(
          leading: CircleAvatar(
            radius: 22,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            child: Icon(
              Icons.person_outline_rounded,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          title: Text(
            tr('Offline Mode'),
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          subtitle: Text(
            tr('Not signed in'),
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: authState.isLoading
                ? const Center(child: CircularProgressIndicator())
                : FilledButton.icon(
                    onPressed: () =>
                        ref.read(authStateProvider.notifier).signInWithGoogle(),
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: Text(tr('Sign in with Google')),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildThemeSection(WidgetRef ref, ThemeMode current, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Theme'),
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(tr('System')),
                icon: const Icon(Icons.brightness_auto_rounded, size: 18),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text(tr('Light')),
                icon: const Icon(Icons.light_mode_rounded, size: 18),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text(tr('Dark')),
                icon: const Icon(Icons.dark_mode_rounded, size: 18),
              ),
            ],
            selected: {current},
            onSelectionChanged: (modes) =>
                ref.read(themeModeProvider.notifier).setTheme(modes.first),
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            tr('Task card size'),
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<double>(
            segments: [
              ButtonSegment(value: 0.85, label: Text(tr('Small'))),
              ButtonSegment(value: 1.0, label: Text(tr('Normal'))),
              ButtonSegment(value: 1.15, label: Text(tr('Large'))),
            ],
            selected: {ref.watch(cardScaleProvider)},
            onSelectionChanged: (v) =>
                ref.read(cardScaleProvider.notifier).set(v.first),
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            tr('Week starts on'),
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: DateTime.monday, label: Text(tr('Monday'))),
              ButtonSegment(value: DateTime.sunday, label: Text(tr('Sunday'))),
            ],
            selected: {ref.watch(weekStartProvider)},
            onSelectionChanged: (v) =>
                ref.read(weekStartProvider.notifier).set(v.first),
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageSection(
      WidgetRef ref, AppLanguage current, ThemeData theme) {
    return ListTile(
      title: Text(
        tr('Language'),
        style: const TextStyle(),
      ),
      trailing: DropdownButton<AppLanguage>(
        value: current,
        underline: const SizedBox.shrink(),
        items: AppLanguage.values
            .map((l) => DropdownMenuItem(
                  value: l,
                  child: Text(l.displayName),
                ))
            .toList(),
        onChanged: (lang) {
          if (lang != null) {
            ref.read(languageProvider.notifier).setLanguage(lang);
          }
        },
      ),
    );
  }

  Widget _buildInputMethodsSection(WidgetRef ref, ThemeData theme) {
    final ways = [
      (
        manualInputEnabledProvider,
        Icons.add_rounded,
        tr('Type a task'),
        tr('The "+" button: a form with every field'),
      ),
      (
        voiceInputEnabledProvider,
        Icons.mic_none_rounded,
        tr('Dictate a task'),
        tr('The microphone button'),
      ),
      (
        oneLineInputEnabledProvider,
        Icons.short_text_rounded,
        tr('Write in one line'),
        tr('AI fills in the date, priority and project from one line'),
      ),
    ];
    final on = [for (final w in ways) ref.watch(w.$1)];
    final count = on.where((v) => v).length;
    final hint = TextStyle(
      fontSize: 12,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
    );
    // One way always stays on, so a task can still be added.
    return Column(
      children: [
        for (var i = 0; i < ways.length; i++)
          SwitchListTile(
            secondary: Icon(ways[i].$2),
            title: Text(ways[i].$3),
            subtitle: Text(
              on[i] && count == 1
                  ? tr('Turn on another way to hide this one')
                  : ways[i].$4,
              style: hint,
            ),
            value: on[i],
            onChanged: on[i] && count == 1
                ? null
                : (v) => ref.read(ways[i].$1.notifier).setValue(v),
          ),
        if (on[1])
          ListTile(
            leading: const Icon(Icons.translate_rounded),
            title: Text(tr('Recognition language')),
            subtitle: Text(
              ref.watch(voiceLanguageProvider) == 'auto'
                  ? tr('Russian and English are told apart while you speak')
                  : tr('Only this language is recognized'),
              style: hint,
            ),
            trailing: DropdownButton<String>(
              value: ref.watch(voiceLanguageProvider),
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: 'auto', child: Text(tr('Automatic'))),
                const DropdownMenuItem(value: 'ru', child: Text('Русский')),
                const DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (v) {
                if (v != null) ref.read(voiceLanguageProvider.notifier).set(v);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildRemindersSection(
    BuildContext context,
    WidgetRef ref,
    ThemeData theme,
  ) {
    final settings = ref.watch(persistentRemindersProvider);
    final notifier = ref.read(persistentRemindersProvider.notifier);
    final hint = TextStyle(
      fontSize: 12,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
    );
    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined),
          title: Text(tr('Repeat high-priority reminders')),
          subtitle: Text(
            tr('Until you tap Done on the reminder or finish the task'),
            style: hint,
          ),
          value: settings.enabled,
          onChanged: (v) => notifier.update(settings.copyWith(enabled: v)),
        ),
        if (settings.enabled) ...[
          ListTile(
            leading: const Icon(Icons.timelapse_rounded),
            title: Text(tr('Repeat every')),
            trailing: Text(_formatMinutes(settings.interval.inMinutes)),
            onTap: () async {
              final minutes = await _askNumber(
                context,
                title: tr('Repeat every'),
                unit: tr('minutes'),
                initial: settings.interval.inMinutes,
                max: PersistentReminders.maxInterval.inMinutes,
              );
              if (minutes != null) {
                await notifier.update(
                  settings.copyWith(interval: Duration(minutes: minutes)),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.repeat_rounded),
            title: Text(tr('Repeat at most')),
            trailing: Text(
              trCount(
                settings.repeats,
                one: 'time',
                other: 'times',
                ruOne: 'раз',
                ruFew: 'раза',
                ruMany: 'раз',
              ),
            ),
            onTap: () async {
              final times = await _askNumber(
                context,
                title: tr('Repeat at most'),
                unit: tr('times'),
                initial: settings.repeats,
                max: PersistentReminders.maxRepeats,
              );
              if (times != null) {
                await notifier.update(settings.copyWith(repeats: times));
              }
            },
          ),
        ],
      ],
    );
  }

  static String _formatMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    final min = tr('{0} min', {'0': m});
    final hours = tr('{0} h', {'0': h});
    if (h == 0) return min;
    return m == 0 ? hours : '$hours $min';
  }

  /// A whole number from 1 to [max], or null if cancelled.
  Future<int?> _askNumber(
    BuildContext context, {
    required String title,
    required String unit,
    required int initial,
    required int max,
  }) {
    final controller = TextEditingController(text: '$initial');
    return showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final value = int.tryParse(controller.text.trim());
          final valid = value != null && value >= 1 && value <= max;
          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (valid) Navigator.pop(ctx, value);
              },
              decoration: InputDecoration(
                suffixText: unit,
                errorText: valid ? null : tr('From 1 to {0}', {'0': max}),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(tr('Cancel')),
              ),
              FilledButton(
                onPressed: valid ? () => Navigator.pop(ctx, value) : null,
                child: Text(tr('Save')),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCalendarSection(
    BuildContext context,
    WidgetRef ref,
    CalendarSettingsState settings,
    ThemeData theme,
  ) {
    final calendarError = ref.read(calendarSyncServiceProvider).lastError;
    return Column(
      children: [
        if (settings.isRequestingPermission)
          const LinearProgressIndicator(minHeight: 2),
        SwitchListTile(
          title: Text(tr('Sync tasks to Google Calendar'),
              style: const TextStyle()),
          subtitle: Text(
            tr('Tasks with a reminder or due date appear in "Voice ToDo" calendar'),
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          value: settings.isSyncEnabled,
          onChanged: settings.isRequestingPermission
              ? null
              : (value) =>
                  ref.read(calendarSettingsProvider.notifier).toggleSync(value),
        ),
        if (settings.isSyncEnabled) ...[
          ListTile(
            title: Text(tr('Sync mode'), style: const TextStyle()),
            trailing: DropdownButton<SyncMode>(
              value: settings.syncMode,
              underline: const SizedBox.shrink(),
              items: SyncMode.values
                  .map((m) => DropdownMenuItem(
                        value: m,
                        child: Text(m.label),
                      ))
                  .toList(),
              onChanged: (mode) {
                if (mode != null) {
                  ref.read(calendarSettingsProvider.notifier).setSyncMode(mode);
                }
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text(tr('Sync now'), style: const TextStyle()),
            trailing: const Icon(Icons.sync_rounded),
            onTap: settings.isRequestingPermission
                ? null
                : () => ref.read(calendarSettingsProvider.notifier).syncNow(),
            subtitle: Text(
              calendarError == null
                  ? tr('Voice ToDo')
                  : tr('Last sync failed. {0}', {'0': calendarError}),
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBackupSection(
    BuildContext context,
    BackupState backupState,
    ThemeData theme,
  ) {
    final lastBackup = backupState.settings.lastBackupAt;
    final subtitle = lastBackup != null
        ? 'Last backup: ${lastBackup.year}-${lastBackup.month.toString().padLeft(2, '0')}-${lastBackup.day.toString().padLeft(2, '0')}'
        : tr('No backups yet');

    return ListTile(
      leading: const Icon(Icons.backup_outlined),
      title: Text(tr('Backup & Restore'), style: const TextStyle()),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
      ),
    );
  }

  Widget _buildWidgetSection(WidgetRef ref, ThemeData theme) {
    final enabled = ref.watch(widgetSyncEnabledProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: Text(tr('Enable widget data sync'), style: const TextStyle()),
          subtitle: Text(
            tr('Updates the task count shown on the widget'),
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          value: enabled,
          onChanged: (v) =>
              ref.read(widgetSyncEnabledProvider.notifier).setValue(v),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            tr('Long-press your home screen → Widgets → AudioNotes to add the widget.'),
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAboutSection(
      BuildContext context, WidgetRef ref, ThemeData theme) {
    final packageInfo = ref.watch(packageInfoProvider);
    return Column(
      children: [
        ListTile(
          key: _tourKey,
          leading: const Icon(Icons.school_outlined),
          title: Text(tr('Show the tour again')),
          onTap: () async {
            await ref.read(tutorialProgressProvider).restart();
            if (context.mounted) Navigator.pop(context);
          },
        ),
        ListTile(
          leading: const Icon(Icons.info_outline_rounded),
          title: Text(tr('Version')),
          trailing: packageInfo.when(
            data: (info) => Text(
              '${info.version} (${info.buildNumber})',
              style: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            loading: () => const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            error: (_, __) => const Text('—'),
          ),
        ),
        packageInfo.when(
          data: (info) => AppUpdateTile(
            currentBuild: int.tryParse(info.buildNumber) ?? 0,
            packageName: info.packageName,
          ),
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        ListTile(
          leading: const Icon(Icons.balance_rounded),
          title: Text(tr('Open Source Licenses')),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => showLicensePage(
            context: context,
            applicationName: tr('AudioNotes'),
            applicationVersion: packageInfo.valueOrNull?.version ?? '',
          ),
        ),
      ],
    );
  }
}

// ─── AI Insights settings section ────────────────────────────────────────────

class _AIInsightsSection extends ConsumerStatefulWidget {
  const _AIInsightsSection();

  @override
  ConsumerState<_AIInsightsSection> createState() => _AIInsightsSectionState();
}

class _AIInsightsSectionState extends ConsumerState<_AIInsightsSection> {
  late TextEditingController _keyController;
  bool _obscureKey = true;

  static const _openAiModels = ['gpt-4o-mini', 'gpt-4o', 'gpt-4-turbo'];
  static const _anthropicModels = [
    'claude-haiku-4-5-20251001',
    'claude-sonnet-5',
  ];
  // Free endpoints on build.nvidia.com; the catalogue changes over time.
  static const _nvidiaModels = [
    AppConstants.nvidiaDefaultModel,
    'openai/gpt-oss-120b',
    'deepseek-ai/deepseek-v3.1',
    'qwen/qwen3-next-80b-a3b-instruct',
  ];
  static const _mockModels = ['mock'];

  List<String> _modelsFor(AIProviderType type) => switch (type) {
        AIProviderType.openai => _openAiModels,
        AIProviderType.anthropic => _anthropicModels,
        AIProviderType.nvidia => _nvidiaModels,
        AIProviderType.mock => _mockModels,
      };

  @override
  void initState() {
    super.initState();
    final key = ref.read(aiSettingsProvider).apiKeyOverride ?? '';
    _keyController = TextEditingController(text: key);
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(aiSettingsProvider);
    final theme = Theme.of(context);
    final models = _modelsFor(settings.providerType);
    final safeModel =
        models.contains(settings.model) ? settings.model : models.first;

    return Column(
      children: [
        SwitchListTile(
          title: Text(tr('Enable AI Insights')),
          subtitle: Text(tr('Ask questions about your tasks')),
          value: settings.isEnabled,
          onChanged: (v) => _update(settings.copyWith(isEnabled: v)),
        ),
        ListTile(
          title: Text(tr('Provider')),
          trailing: DropdownButton<AIProviderType>(
            value: settings.providerType,
            underline: const SizedBox.shrink(),
            items: AIProviderType.values
                .map((t) => DropdownMenuItem(
                      value: t,
                      child: Text(_providerLabel(t)),
                    ))
                .toList(),
            onChanged: (t) {
              if (t == null) return;
              final newModels = _modelsFor(t);
              _update(settings.copyWith(
                providerType: t,
                model: newModels.first,
              ));
            },
          ),
        ),
        ListTile(
          title: Text(tr('Model')),
          trailing: DropdownButton<String>(
            value: safeModel,
            underline: const SizedBox.shrink(),
            items: models
                .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                .toList(),
            onChanged: (m) {
              if (m != null) _update(settings.copyWith(model: m));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: TextField(
            controller: _keyController,
            obscureText: _obscureKey,
            decoration: InputDecoration(
              labelText: settings.providerType == AIProviderType.nvidia
                  ? tr('NVIDIA API key')
                  : tr('API key override (optional)'),
              helperText: settings.providerType == AIProviderType.nvidia
                  ? tr('Free key: build.nvidia.com → API Keys')
                  : tr('Leave empty to use the --dart-define key'),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_obscureKey
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
            onChanged: (v) => _update(settings.copyWith(apiKeyOverride: v)),
          ),
        ),
        const SizedBox(height: 4),
        SwitchListTile(
          title: Text(tr('Save conversation history')),
          value: settings.historyEnabled,
          onChanged: (v) => _update(settings.copyWith(historyEnabled: v)),
        ),
        if (settings.historyEnabled) ...[
          ListTile(
            leading: const Icon(Icons.history_outlined),
            title: Text(tr('View history')),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const AIHistoryScreen(),
              ),
            ),
          ),
          ListTile(
            leading: Icon(Icons.delete_sweep_outlined,
                color: theme.colorScheme.error),
            title: Text(tr('Clear all history'),
                style: TextStyle(color: theme.colorScheme.error)),
            onTap: () => _confirmClearHistory(context),
          ),
        ],
      ],
    );
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Clear all AI history?')),
        content:
            Text(tr('This will permanently delete all saved conversations.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Clear')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(aiConversationRepositoryProvider).deleteAll();
      ref.invalidate(aiConversationsProvider);
    }
  }

  void _update(AISettings updated) {
    ref.read(aiSettingsProvider.notifier).update(updated);
  }

  String _providerLabel(AIProviderType type) => switch (type) {
        AIProviderType.openai => tr('OpenAI'),
        AIProviderType.anthropic => tr('Anthropic'),
        AIProviderType.nvidia => tr('NVIDIA (free)'),
        AIProviderType.mock => tr('Mock (offline)'),
      };
}
