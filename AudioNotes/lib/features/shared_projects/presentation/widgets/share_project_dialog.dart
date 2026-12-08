import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../tasks/domain/entities/project.dart';
import '../providers/shared_projects_providers.dart';
import '../state/shared_projects_state.dart';

class ShareProjectDialog extends ConsumerStatefulWidget {
  const ShareProjectDialog({required this.project, super.key});

  final Project project;

  @override
  ConsumerState<ShareProjectDialog> createState() => _ShareProjectDialogState();
}

class _ShareProjectDialogState extends ConsumerState<ShareProjectDialog> {
  final _controller = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shared = ref.watch(sharedProjectsProvider);

    ref.listen<SharedProjectsState>(sharedProjectsProvider, (prev, next) {
      if (!mounted) return;
      if (next.successMessage != null &&
          next.successMessage != prev?.successMessage) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.successMessage!)),
        );
        ref.read(sharedProjectsProvider.notifier).clearMessages();
      }
      if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage) {
        setState(() => _localError = next.errorMessage);
        ref.read(sharedProjectsProvider.notifier).clearMessages();
      }
    });

    return AlertDialog(
      title: Text(tr('Share "{0}"', {'0': widget.project.name})),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Enter the email address of a Voice ToDo user.'),
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: 'user@example.com',
              border: const OutlineInputBorder(),
              errorText: _localError,
            ),
            onChanged: (_) {
              if (_localError != null) setState(() => _localError = null);
            },
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed:
              shared.isLoading ? null : () => Navigator.of(context).pop(),
          child: Text(tr('Cancel')),
        ),
        FilledButton(
          onPressed: shared.isLoading ? null : _submit,
          child: shared.isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(tr('Send invite')),
        ),
      ],
    );
  }

  void _submit() {
    final email = _controller.text.trim();
    if (email.isEmpty) {
      setState(() => _localError = tr('Please enter an email address.'));
      return;
    }
    if (!email.contains('@')) {
      setState(() => _localError = tr('Please enter a valid email address.'));
      return;
    }
    ref
        .read(sharedProjectsProvider.notifier)
        .shareProject(widget.project, email);
  }
}
