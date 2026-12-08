import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../features/tasks/presentation/providers/providers.dart';
import '../../domain/entities/backup_settings.dart';
import '../../domain/entities/export_format.dart';
import '../../domain/entities/restore_strategy.dart';
import '../providers/backup_providers.dart';
import '../state/backup_state.dart';
import '../widgets/backup_list_tile.dart';
import '../widgets/backup_stats_card.dart';
import '../widgets/restore_strategy_dialog.dart';
import 'import_preview_screen.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(backupProvider).settings.isDriveAuthorized) {
        ref.read(backupProvider.notifier).loadBackups();
      }
    });
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backupState = ref.watch(backupProvider);

    ref.listen<BackupState>(backupProvider, (_, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: theme.colorScheme.error,
          ),
        );
        ref.read(backupProvider.notifier).clearMessages();
      }
      if (next.successMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.successMessage!)),
        );
        ref.read(backupProvider.notifier).clearMessages();
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(tr('Backup & Restore'))),
      body: ListView(
        children: [
          _buildSectionHeader(theme, tr('Google Drive')),
          _buildDriveSection(context, backupState, theme),
          const Divider(height: 32),
          _buildSectionHeader(theme, tr('Export')),
          _buildExportSection(context, backupState, theme),
          const Divider(height: 32),
          _buildSectionHeader(theme, tr('Import')),
          _buildImportSection(context, backupState, theme),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ─── Drive section ────────────────────────────────────────────────────────────

  Widget _buildDriveSection(
    BuildContext context,
    BackupState state,
    ThemeData theme,
  ) {
    if (!state.settings.isDriveAuthorized) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                const SizedBox(height: 12),
                Text(
                  tr('Connect Google Drive to enable cloud backups'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () =>
                      ref.read(backupProvider.notifier).enableDriveBackup(),
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: Text(tr('Enable Drive Backup')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        SwitchListTile(
          title: Text(tr('Automatic backup')),
          subtitle: Text(tr('Back up on app resume')),
          value: state.settings.isEnabled,
          onChanged: (v) => ref.read(backupProvider.notifier).toggleEnabled(v),
        ),
        if (state.settings.isEnabled) ...[
          ListTile(
            title: Text(tr('Frequency')),
            trailing: DropdownButton<BackupFrequency>(
              value: state.settings.frequency,
              underline: const SizedBox(),
              items: BackupFrequency.values
                  .map(
                    (f) => DropdownMenuItem(
                      value: f,
                      child: Text(f.label),
                    ),
                  )
                  .toList(),
              onChanged: (f) {
                if (f != null) {
                  ref.read(backupProvider.notifier).updateFrequency(f);
                }
              },
            ),
          ),
          SwitchListTile(
            title: Text(tr('Encrypt backups')),
            subtitle: Text(tr('Requires a password for each backup')),
            value: state.settings.encryptionEnabled,
            onChanged: (v) =>
                ref.read(backupProvider.notifier).toggleEncryption(v),
          ),
          if (state.settings.encryptionEnabled)
            ListTile(
              leading:
                  Icon(Icons.info_outline, color: theme.colorScheme.secondary),
              title: Text(
                tr('Automatic backup is disabled when encryption is on — '
                    'password cannot be stored.'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
            ),
        ],
        const Divider(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.settings.encryptionEnabled) ...[
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: tr('Backup password'),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (state.isCreatingBackup)
                const LinearProgressIndicator()
              else
                FilledButton.icon(
                  onPressed: _createBackup,
                  icon: const Icon(Icons.backup_outlined),
                  label: Text(tr('Backup Now')),
                ),
              if (state.settings.lastBackupAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    tr('Last backup: {0}',
                        {'0': _fmtDate(state.settings.lastBackupAt!)}),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (state.backups.isNotEmpty) BackupStatsCard(backups: state.backups),
        _buildBackupList(state, theme),
      ],
    );
  }

  Widget _buildBackupList(BackupState state, ThemeData theme) {
    if (state.isLoadingBackups) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.backups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Text(
            tr('No backups yet.'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return Column(
      children: state.backups
          .map(
            (backup) => BackupListTile(
              backup: backup,
              onDelete: () =>
                  ref.read(backupProvider.notifier).deleteBackup(backup.fileId),
              onRestore: () => _showRestoreDialog(backup),
            ),
          )
          .toList(),
    );
  }

  // ─── Export section ───────────────────────────────────────────────────────────

  Widget _buildExportSection(
    BuildContext context,
    BackupState state,
    ThemeData theme,
  ) {
    final formats = [
      (ExportFormat.json, Icons.code_outlined),
      (ExportFormat.csv, Icons.table_chart_outlined),
      (ExportFormat.pdf, Icons.picture_as_pdf_outlined),
    ];

    if (state.isExporting) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: LinearProgressIndicator(),
      );
    }

    return Column(
      children: formats
          .map(
            ((ExportFormat, IconData) entry) => ListTile(
              leading: Icon(entry.$2),
              title: Text(tr('Export as {0}', {'0': entry.$1.label})),
              trailing: const Icon(Icons.share_outlined),
              onTap: () =>
                  ref.read(backupProvider.notifier).exportData(entry.$1),
            ),
          )
          .toList(),
    );
  }

  // ─── Import section ───────────────────────────────────────────────────────────

  Widget _buildImportSection(
    BuildContext context,
    BackupState state,
    ThemeData theme,
  ) {
    if (state.isImporting) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: LinearProgressIndicator(),
      );
    }

    return ListTile(
      leading: const Icon(Icons.upload_file_outlined),
      title: Text(tr('Import from file')),
      subtitle: Text(tr('JSON, CSV, or encrypted .gz file')),
      trailing: const Icon(Icons.chevron_right),
      onTap: _pickAndPreviewImport,
    );
  }

  // ─── Section header ───────────────────────────────────────────────────────────

  Widget _buildSectionHeader(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ─── Actions ─────────────────────────────────────────────────────────────────

  void _createBackup() {
    final encrypt = ref.read(backupProvider).settings.encryptionEnabled;
    final password = encrypt ? _passwordController.text.trim() : null;
    if (encrypt && (password == null || password.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Please enter a backup password.'))),
      );
      return;
    }
    ref.read(backupProvider.notifier).createBackup(
          encrypt: encrypt,
          password: password,
        );
  }

  Future<void> _showRestoreDialog(dynamic backup) async {
    final result =
        await showDialog<({RestoreStrategy strategy, String? password})>(
      context: context,
      builder: (_) => RestoreStrategyDialog(backup: backup),
    );
    if (result == null || !mounted) return;

    await ref.read(backupProvider.notifier).restoreFromDrive(
          backup.fileId as String,
          result.strategy,
          password: result.password,
        );

    if (!mounted) return;
    unawaited(ref.read(tasksProvider.notifier).loadTasks());
    unawaited(ref.read(projectsProvider.notifier).loadProjects());
  }

  Future<void> _pickAndPreviewImport() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json', 'gz', 'csv'],
    );
    final filePath = result?.files.single.path;
    if (filePath == null || !mounted) return;

    final preview =
        await ref.read(backupProvider.notifier).getImportPreview(filePath);

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ImportPreviewScreen(
          filePath: filePath,
          preview: preview,
        ),
      ),
    );

    if (!mounted) return;
    unawaited(ref.read(tasksProvider.notifier).loadTasks());
    unawaited(ref.read(projectsProvider.notifier).loadProjects());
  }

  String _fmtDate(DateTime dt) => DateFormat.yMMMd().add_Hm().format(dt);
}
