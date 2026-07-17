import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/auth/domain/entities/auth_status.dart';
import '../../../../core/auth/presentation/notifiers/language_notifier.dart';
import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/auth/presentation/state/auth_state.dart';
import '../../../../core/calendar/domain/entities/sync_mode.dart';
import '../../../../core/calendar/presentation/providers/calendar_providers.dart';
import '../../../../core/calendar/presentation/state/calendar_settings_state.dart';
import '../../../backup/presentation/providers/backup_providers.dart';
import '../../../backup/presentation/screens/backup_screen.dart';
import '../../../backup/presentation/state/backup_state.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        title: Text('Settings', style: theme.textTheme.titleLarge),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _buildSectionHeader(theme, 'Account'),
          _buildAccountSection(context, ref, authState, theme),
          const Divider(height: 32),
          _buildSectionHeader(theme, 'Appearance'),
          _buildThemeSection(ref, themeMode, theme),
          const Divider(height: 32),
          _buildSectionHeader(theme, 'Language'),
          _buildLanguageSection(ref, language, theme),
          if (authState.status == AuthStatus.authenticated) ...[
            const Divider(height: 32),
            _buildSectionHeader(theme, 'Calendar Sync'),
            _buildCalendarSection(context, ref, calendarSettings, theme),
            const Divider(height: 32),
            _buildSectionHeader(theme, 'Backup & Restore'),
            _buildBackupSection(context, backupState, theme),
          ],
          const Divider(height: 32),
          _buildSectionHeader(theme, 'About'),
          _buildAboutSection(context, ref, theme),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.primary,
          letterSpacing: 0.8,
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
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              user.email,
              style: GoogleFonts.inter(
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
                label: const Text('Sign out'),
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
            'Offline Mode',
            style: GoogleFonts.inter(fontWeight: FontWeight.w500),
          ),
          subtitle: Text(
            'Not signed in',
            style: GoogleFonts.inter(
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
                    label: const Text('Sign in with Google'),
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
            'Theme',
            style: GoogleFonts.inter(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text('System'),
                icon: Icon(Icons.brightness_auto_rounded, size: 18),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text('Light'),
                icon: Icon(Icons.light_mode_rounded, size: 18),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text('Dark'),
                icon: Icon(Icons.dark_mode_rounded, size: 18),
              ),
            ],
            selected: {current},
            onSelectionChanged: (modes) =>
                ref.read(themeModeProvider.notifier).setTheme(modes.first),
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
        'Language',
        style: GoogleFonts.inter(),
      ),
      subtitle: Text(
        'Applies after restart',
        style: GoogleFonts.inter(
          fontSize: 12,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
        ),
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

  Widget _buildCalendarSection(
    BuildContext context,
    WidgetRef ref,
    CalendarSettingsState settings,
    ThemeData theme,
  ) {
    return Column(
      children: [
        if (settings.isRequestingPermission)
          const LinearProgressIndicator(minHeight: 2),
        SwitchListTile(
          title:
              Text('Sync tasks to Google Calendar', style: GoogleFonts.inter()),
          subtitle: Text(
            'Tasks with reminders appear in "Voice ToDo" calendar',
            style: GoogleFonts.inter(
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
            title: Text('Sync mode', style: GoogleFonts.inter()),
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
            title: Text('Calendar', style: GoogleFonts.inter()),
            subtitle: Text(
              'Voice ToDo',
              style: GoogleFonts.inter(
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
        : 'No backups yet';

    return ListTile(
      leading: const Icon(Icons.backup_outlined),
      title: Text('Backup & Restore', style: GoogleFonts.inter()),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.inter(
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

  Widget _buildAboutSection(
      BuildContext context, WidgetRef ref, ThemeData theme) {
    final packageInfo = ref.watch(packageInfoProvider);
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.info_outline_rounded),
          title: const Text('Version'),
          trailing: packageInfo.when(
            data: (info) => Text(
              '${info.version} (${info.buildNumber})',
              style: GoogleFonts.inter(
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
        ListTile(
          leading: const Icon(Icons.balance_rounded),
          title: const Text('Open Source Licenses'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'AudioNotes',
            applicationVersion: packageInfo.valueOrNull?.version ?? '',
          ),
        ),
      ],
    );
  }
}
