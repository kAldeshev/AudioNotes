import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../domain/entities/import_preview.dart';
import '../../domain/entities/restore_strategy.dart';
import '../providers/backup_providers.dart';

class ImportPreviewScreen extends ConsumerStatefulWidget {
  const ImportPreviewScreen({
    super.key,
    required this.filePath,
    required this.preview,
  });

  final String filePath;
  final ImportPreview preview;

  @override
  ConsumerState<ImportPreviewScreen> createState() =>
      _ImportPreviewScreenState();
}

class _ImportPreviewScreenState extends ConsumerState<ImportPreviewScreen> {
  RestoreStrategy _strategy = RestoreStrategy.merge;
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backupState = ref.watch(backupProvider);

    ref.listen(backupProvider, (_, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: theme.colorScheme.error,
          ),
        );
        ref.read(backupProvider.notifier).clearMessages();
      }
      if (next.successMessage != null && !next.isImporting) {
        Navigator.pop(context);
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(tr('Import Preview'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _statRow(
              theme,
              label: tr('New tasks'),
              value: widget.preview.newTaskCount.toString(),
              color: theme.colorScheme.primary,
            ),
            _statRow(
              theme,
              label: tr('Updated tasks'),
              value: widget.preview.updatedTaskCount.toString(),
              color: theme.colorScheme.secondary,
            ),
            _statRow(
              theme,
              label: tr('Skipped tasks (same or older)'),
              value: widget.preview.skippedTaskCount.toString(),
              color: theme.colorScheme.onSurfaceVariant,
            ),
            if (widget.preview.newProjectCount > 0)
              _statRow(
                theme,
                label: tr('New projects'),
                value: widget.preview.newProjectCount.toString(),
                color: theme.colorScheme.tertiary,
              ),
            const SizedBox(height: 8),
            Text(
              tr(
                  'Total in file: {0} tasks, '
                  '{1} projects',
                  {
                    '0': widget.preview.totalTasksInFile,
                    '1': widget.preview.totalProjectsInFile
                  }),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (widget.preview.warningMessage != null) ...[
              const SizedBox(height: 12),
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.warning_outlined,
                          color: theme.colorScheme.onErrorContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr(widget.preview.warningMessage!),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(tr('Restore strategy'), style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<RestoreStrategy>(
              segments: RestoreStrategy.values
                  .map(
                    (s) => ButtonSegment<RestoreStrategy>(
                      value: s,
                      label: Text(s.label),
                    ),
                  )
                  .toList(),
              selected: {_strategy},
              onSelectionChanged: (v) => setState(() => _strategy = v.first),
            ),
            if (widget.preview.requiresPassword) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: tr('File password'),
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
            ],
            const SizedBox(height: 24),
            if (backupState.isImporting)
              const LinearProgressIndicator()
            else
              FilledButton.icon(
                onPressed: _executeImport,
                icon: const Icon(Icons.download_outlined),
                label: Text(tr('Import')),
              ),
          ],
        ),
      ),
    );
  }

  void _executeImport() {
    final password = widget.preview.requiresPassword
        ? _passwordController.text.trim()
        : null;
    ref.read(backupProvider.notifier).executeImport(
          widget.filePath,
          _strategy,
          password: password?.isEmpty == true ? null : password,
        );
  }

  Widget _statRow(
    ThemeData theme, {
    required String label,
    required String value,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
