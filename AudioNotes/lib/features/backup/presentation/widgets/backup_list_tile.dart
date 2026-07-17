import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/backup_entry.dart';

class BackupListTile extends StatelessWidget {
  const BackupListTile({
    super.key,
    required this.backup,
    required this.onRestore,
    required this.onDelete,
  });

  final BackupEntry backup;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = DateFormat('MMM d, y — HH:mm');
    final sizeStr = _formatBytes(backup.sizeBytes);
    final displayName = backup.fileName.length > 40
        ? '${backup.fileName.substring(0, 37)}…'
        : backup.fileName;

    return ListTile(
      leading: Icon(
        backup.isEncrypted ? Icons.lock_outline : Icons.backup_outlined,
        color: theme.colorScheme.primary,
      ),
      title: Text(displayName, style: theme.textTheme.bodyMedium),
      subtitle: Text(
        '${fmt.format(backup.createdAt)} · $sizeStr',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.restore_outlined),
            tooltip: 'Restore',
            onPressed: onRestore,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete',
            color: theme.colorScheme.error,
            onPressed: () => _confirmDelete(context),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete backup?'),
        content: Text(
          'This will permanently delete "${backup.fileName}" from Google Drive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx, true);
              onDelete();
            },
            child: const Text('Delete'),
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
