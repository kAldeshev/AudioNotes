import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/l10n.dart';
import '../../domain/entities/backup_entry.dart';

class BackupStatsCard extends StatelessWidget {
  const BackupStatsCard({super.key, required this.backups});

  final List<BackupEntry> backups;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalBytes = backups.fold<int>(0, (sum, b) => sum + b.sizeBytes);
    final oldest = backups.isNotEmpty ? backups.last.createdAt : null;
    final newest = backups.isNotEmpty ? backups.first.createdAt : null;
    final fmt = DateFormat.yMMMd();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            _statItem(
              theme,
              icon: Icons.backup_outlined,
              label: tr('Backups'),
              value: backups.length.toString(),
            ),
            _statItem(
              theme,
              icon: Icons.storage_outlined,
              label: tr('Total size'),
              value: _formatBytes(totalBytes),
            ),
            _statItem(
              theme,
              icon: Icons.calendar_today_outlined,
              label: tr('Oldest'),
              value: oldest != null ? fmt.format(oldest) : '—',
            ),
            _statItem(
              theme,
              icon: Icons.update_outlined,
              label: tr('Newest'),
              value: newest != null ? fmt.format(newest) : '—',
            ),
          ],
        ),
      ),
    );
  }

  Widget _statItem(
    ThemeData theme, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
