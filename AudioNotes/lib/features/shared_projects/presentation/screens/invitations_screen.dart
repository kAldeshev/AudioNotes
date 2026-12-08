import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/l10n.dart';
import '../../domain/entities/project_invitation.dart';
import '../providers/shared_projects_providers.dart';
import '../state/shared_projects_state.dart';

class InvitationsScreen extends ConsumerWidget {
  const InvitationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sharedProjectsProvider);

    ref.listen<SharedProjectsState>(sharedProjectsProvider, (prev, next) {
      if (!context.mounted) return;
      final msg = next.successMessage ?? next.errorMessage;
      if (msg != null &&
          (msg != prev?.successMessage && msg != prev?.errorMessage)) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
        ref.read(sharedProjectsProvider.notifier).clearMessages();
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(tr('Invitations'))),
      body: state.pendingInvitations.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.mail_outline_rounded,
                    size: 64,
                    color: Theme.of(context)
                        .colorScheme
                        .outline
                        .withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tr('No pending invitations'),
                    style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: state.pendingInvitations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final inv = state.pendingInvitations[index];
                return _InvitationCard(
                  invitation: inv,
                  isLoading: state.isLoading,
                );
              },
            ),
    );
  }
}

class _InvitationCard extends ConsumerWidget {
  const _InvitationCard({
    required this.invitation,
    required this.isLoading,
  });

  final ProjectInvitation invitation;
  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = invitation.projectColor != 0
        ? Color(invitation.projectColor)
        : theme.colorScheme.primary;
    final dateStr = DateFormat.MMMd().format(invitation.createdAt);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.folder_rounded, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    invitation.projectName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              tr('From {0} ({1})', {
                '0': invitation.ownerDisplayName,
                '1': invitation.ownerEmail
              }),
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            Text(
              tr('Sent {0}', {'0': dateStr}),
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isLoading
                        ? null
                        : () => ref
                            .read(sharedProjectsProvider.notifier)
                            .declineInvitation(invitation),
                    child: Text(tr('Decline')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: isLoading
                        ? null
                        : () => ref
                            .read(sharedProjectsProvider.notifier)
                            .acceptInvitation(invitation),
                    child: Text(tr('Accept')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
