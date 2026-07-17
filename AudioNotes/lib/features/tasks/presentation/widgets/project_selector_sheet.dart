import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_constants.dart';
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
                Text('Projects', style: theme.textTheme.titleLarge),
                const Spacer(),
                TextButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('New'),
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
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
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
            ),
        ],
      ),
    );
  }

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New project'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Project name…',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Create'),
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
        title: const Text('Rename project'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rename'),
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
          title: const Text('Delete project?'),
          content: Text(
            'All tasks in «${project.name}» will be moved to Inbox.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref.read(projectsProvider.notifier).deleteProject(project);
      // If we were viewing the deleted project, switch to Inbox
      if (currentProjectId == project.id) {
        ref
            .read(tasksProvider.notifier)
            .setCurrentProject(AppConstants.inboxProjectId);
      }
      // Reload tasks so migrated tasks appear in Inbox
      await ref.read(tasksProvider.notifier).loadTasks();
      if (context.mounted) Navigator.pop(context);
    }
  }
}

class _ProjectTile extends StatelessWidget {
  final Project project;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  const _ProjectTile({
    required this.project,
    required this.isSelected,
    required this.onTap,
    this.onRename,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(
        isSelected ? Icons.folder_rounded : Icons.folder_outlined,
        color:
            isSelected ? theme.colorScheme.primary : theme.colorScheme.outline,
      ),
      title: Text(
        project.name,
        style: GoogleFonts.inter(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSelected)
            Icon(Icons.check_rounded,
                size: 18, color: theme.colorScheme.primary),
          if (onRename != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 18),
              onPressed: onRename,
              visualDensity: VisualDensity.compact,
            ),
          if (onDelete != null)
            IconButton(
              icon: Icon(Icons.delete_outline_rounded,
                  size: 18, color: theme.colorScheme.error),
              onPressed: onDelete,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
      onTap: onTap,
    );
  }
}
