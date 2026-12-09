import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/domain/entities/auth_status.dart';
import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../notion_sync/presentation/providers/notion_providers.dart';
import '../../../shared_projects/presentation/providers/shared_projects_providers.dart';
import '../../../shared_projects/presentation/screens/invitations_screen.dart';
import '../../../shared_projects/presentation/screens/project_members_screen.dart';
import '../../../shared_projects/presentation/widgets/share_project_dialog.dart';
import '../../domain/entities/project.dart';
import '../providers/providers.dart';

class ProjectSelectorSheet extends ConsumerWidget {
  const ProjectSelectorSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectsState = ref.watch(projectsProvider);
    final currentProjectId = ref.watch(
      tasksProvider.select((s) => s.currentProjectId),
    );
    final invitations = ref.watch(
      sharedProjectsProvider.select((s) => s.pendingInvitations.length),
    );
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        0,
        16,
        0,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Text(tr('Projects'), style: theme.textTheme.titleLarge),
                const Spacer(),
                Badge(
                  isLabelVisible: invitations > 0,
                  label: Text('$invitations'),
                  child: IconButton(
                    icon: const Icon(Icons.mail_outline_rounded),
                    tooltip: tr('Invitations'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const InvitationsScreen(),
                      ),
                    ),
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(tr('New')),
                  onPressed: () => _showCreateDialog(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (projectsState.isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Flexible(
                child: ListView.builder(
              shrinkWrap: true,
              itemCount: projectsState.projects.length,
              itemBuilder: (context, index) {
                final project = projectsState.projects[index];
                final isSelected = project.id == currentProjectId;
                return _ProjectTile(
                  project: project,
                  isSelected: isSelected,
                  onTap: () {
                    ref
                        .read(tasksProvider.notifier)
                        .setCurrentProject(project.id);
                    Navigator.pop(context);
                  },
                  onRename: project.id == AppConstants.inboxProjectId
                      ? null
                      : () => _showRenameDialog(context, ref, project),
                  onDelete: project.id == AppConstants.inboxProjectId
                      ? null
                      : () => _confirmDelete(
                          context, ref, project, currentProjectId),
                );
              },
            )),
        ],
      ),
    );
  }

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('New project')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: tr('Project name…'),
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Create')),
          ),
        ],
      ),
    );

    if (confirmed == true && controller.text.trim().isNotEmpty) {
      await ref
          .read(projectsProvider.notifier)
          .createProject(controller.text.trim(), 0);
    }
  }

  Future<void> _showRenameDialog(
      BuildContext context, WidgetRef ref, Project project) async {
    final controller = TextEditingController(text: project.name);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Rename project')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Rename')),
          ),
        ],
      ),
    );

    if (confirmed == true && controller.text.trim().isNotEmpty) {
      await ref
          .read(projectsProvider.notifier)
          .renameProject(project, controller.text.trim());
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Project project,
    String currentProjectId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return AlertDialog(
          title: Text(tr('Delete project?')),
          content: Text(
            tr('All tasks in «{0}» will be moved to Inbox.',
                {'0': project.name}),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Delete')),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref.read(projectsProvider.notifier).deleteProject(project);
      if (currentProjectId == project.id) {
        ref
            .read(tasksProvider.notifier)
            .setCurrentProject(AppConstants.inboxProjectId);
      }
      await ref.read(tasksProvider.notifier).loadTasks();
      if (context.mounted) Navigator.pop(context);
    }
  }
}

enum _ProjectAction { rename, delete, share, members, stopSharing }

class _ProjectTile extends ConsumerWidget {
  const _ProjectTile({
    required this.project,
    required this.isSelected,
    required this.onTap,
    this.onRename,
    this.onDelete,
  });

  final Project project;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final authState = ref.watch(authStateProvider);
    final isAuthenticated = authState.status == AuthStatus.authenticated;
    final firebaseUid = authState.user?.firebaseUid;
    final isOwner = firebaseUid != null && project.ownerId == firebaseUid;
    final isInbox = project.id == AppConstants.inboxProjectId;

    final notionDatabase = project.isShared
        ? null
        : ref.watch(
            notionSyncProvider.select((s) => s.databases[project.id]),
          );

    final showShare = !isInbox && isAuthenticated && !project.isShared;
    final showMembers = project.isShared;
    final showStopSharing = project.isShared && isOwner;

    return ListTile(
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            isSelected ? Icons.folder_rounded : Icons.folder_outlined,
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
          ),
          if (project.isShared)
            Positioned(
              right: -4,
              bottom: -4,
              child: Icon(
                Icons.group_rounded,
                size: 12,
                color: theme.colorScheme.primary,
              ),
            ),
        ],
      ),
      title: Text(
        project.name,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      subtitle: notionDatabase == null
          ? null
          : Text(tr('Notion: {0}', {'0': notionDatabase.title})),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSelected)
            Icon(Icons.check_rounded,
                size: 18, color: theme.colorScheme.primary),
          if (!isInbox)
            PopupMenuButton<_ProjectAction>(
              icon: const Icon(Icons.more_vert_rounded, size: 18),
              tooltip: tr('Project options'),
              itemBuilder: (ctx) => [
                if (onRename != null)
                  PopupMenuItem(
                    value: _ProjectAction.rename,
                    child: ListTile(
                      leading: const Icon(Icons.edit_outlined, size: 18),
                      title: Text(tr('Rename')),
                      dense: true,
                    ),
                  ),
                if (showShare)
                  PopupMenuItem(
                    value: _ProjectAction.share,
                    child: ListTile(
                      leading: const Icon(Icons.group_add_outlined, size: 18),
                      title: Text(tr('Share')),
                      dense: true,
                    ),
                  ),
                if (showMembers)
                  PopupMenuItem(
                    value: _ProjectAction.members,
                    child: ListTile(
                      leading: const Icon(Icons.group_outlined, size: 18),
                      title: Text(tr('Members')),
                      dense: true,
                    ),
                  ),
                if (showStopSharing)
                  PopupMenuItem(
                    value: _ProjectAction.stopSharing,
                    child: ListTile(
                      leading: Icon(Icons.link_off_rounded,
                          size: 18, color: theme.colorScheme.error),
                      title: Text(tr('Stop Sharing'),
                          style: TextStyle(color: theme.colorScheme.error)),
                      dense: true,
                    ),
                  ),
                if (onDelete != null)
                  PopupMenuItem(
                    value: _ProjectAction.delete,
                    child: ListTile(
                      leading: Icon(Icons.delete_outline_rounded,
                          size: 18, color: theme.colorScheme.error),
                      title: Text(tr('Delete'),
                          style: TextStyle(color: theme.colorScheme.error)),
                      dense: true,
                    ),
                  ),
              ],
              onSelected: (action) => _handleAction(context, ref, action),
            ),
        ],
      ),
      onTap: onTap,
    );
  }

  void _handleAction(
      BuildContext context, WidgetRef ref, _ProjectAction action) {
    switch (action) {
      case _ProjectAction.rename:
        onRename?.call();
      case _ProjectAction.delete:
        onDelete?.call();
      case _ProjectAction.share:
        showDialog<void>(
          context: context,
          builder: (_) => ShareProjectDialog(project: project),
        );
      case _ProjectAction.members:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ProjectMembersScreen(project: project),
          ),
        );
      case _ProjectAction.stopSharing:
        ref.read(sharedProjectsProvider.notifier).stopSharing(project);
    }
  }
}
