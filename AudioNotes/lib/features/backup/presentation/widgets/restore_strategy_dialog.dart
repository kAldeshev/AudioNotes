import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../domain/entities/backup_entry.dart';
import '../../domain/entities/restore_strategy.dart';

class RestoreStrategyDialog extends StatefulWidget {
  const RestoreStrategyDialog({super.key, required this.backup});

  final BackupEntry backup;

  @override
  State<RestoreStrategyDialog> createState() => _RestoreStrategyDialogState();
}

class _RestoreStrategyDialogState extends State<RestoreStrategyDialog> {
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
    return AlertDialog(
      title: Text(tr('Restore backup')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RadioGroup<RestoreStrategy>(
              groupValue: _strategy,
              onChanged: (v) {
                if (v != null) setState(() => _strategy = v);
              },
              child: Column(
                children: RestoreStrategy.values
                    .map(
                      (s) => RadioListTile<RestoreStrategy>(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.label),
                        subtitle: Text(s.description),
                        value: s,
                      ),
                    )
                    .toList(),
              ),
            ),
            if (widget.backup.isEncrypted) ...[
              const SizedBox(height: 12),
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
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Cancel')),
        ),
        FilledButton(
          onPressed: () {
            final password = widget.backup.isEncrypted
                ? _passwordController.text.trim()
                : null;
            Navigator.pop(
              context,
              (strategy: _strategy, password: password),
            );
          },
          child: Text(tr('Restore')),
        ),
      ],
    );
  }
}
