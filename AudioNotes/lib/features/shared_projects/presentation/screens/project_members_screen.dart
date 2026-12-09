import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../domain/entities/project_member.dart';
import '../providers/shared_projects_providers.dart';
import '../state/shared_projects_state.dart';

class ProjectMembersScreen extends ConsumerWidget {
  const ProjectMembersScreen({required this.project, super.key});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firebaseUid = ref.watch(authStateProvider).user?.firebaseUid;
    final isOwner = firebaseUid != null && project.ownerId == firebaseUid;
    final state = ref.watch(sharedProjectsProvider);

    ref.listen<SharedProjectsState>(sharedProjectsProvider, (prev, next) {
      if (!context.mounted) return;
      if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(next.errorMessage!)));
        ref.read(sharedProjectsProvider.notifier).clearMessages();
      }
      if (next.successMessage != null &&
          next.successMessage != prev?.successMessage) {
        Navigator.of(context).pop();
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(tr('Members — {0}', {'0': project.name}))),
      body: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              itemCount: project.members.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final member = project.members[i];
                return _MemberTile(
                  member: member,
                  isCurrentOwner: member.userId == project.ownerId,
                  canRemove: isOwner && member.userId != project.ownerId,
                  onRemove: () => _confirmRemove(context, ref, project, member),
                );
              },
            ),
          ),
          if (isOwner)
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                icon: const Icon(Icons.link_off_rounded),
                label: state.isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(tr('Stop Sharing')),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: state.isLoading
                    ? null
                    : () => _confirmStopSharing(context, ref),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmRemove(
    BuildContext context,
    WidgetRef ref,
    Project project,
    ProjectMember member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Remove member?')),
        content: Text(tr('{0} ({1}) will lose access to this project.',
            {'0': member.displayName, '1': member.email})),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Remove')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      unawaited(ref
          .read(sharedProjectsProvider.notifier)
          .removeMember(project, member.userId));
    }
  }

  Future<void> _confirmStopSharing(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Stop sharing?')),
        content: Text(
            tr('All members will lose access. Tasks remain on your device.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Stop Sharing')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      unawaited(ref.read(sharedProjectsProvider.notifier).stopSharing(project));
    }
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.isCurrentOwner,
    required this.canRemove,
    required this.onRemove,
  });

  final ProjectMember member;
  final bool isCurrentOwner;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.secondaryContainer,
        child: Text(
          member.displayName.isNotEmpty
              ? member.displayName[0].toUpperCase()
              : '?',
          style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              member.displayName,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          if (isCurrentOwner)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                tr('Owner'),
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(member.email, style: const TextStyle(fontSize: 12)),
          Text(
            tr('Joined {0}', {'0': DateFormat.yMMMd().format(member.joinedAt)}),
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
            ),
          ),
        ],
      ),
      trailing: canRemove
          ? IconButton(
              icon: Icon(Icons.person_remove_outlined,
                  color: theme.colorScheme.error, size: 20),
              onPressed: onRemove,
            )
          : null,
    );
  }
}
