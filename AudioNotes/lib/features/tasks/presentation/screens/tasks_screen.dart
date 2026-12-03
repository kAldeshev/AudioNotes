import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/auth/domain/entities/auth_status.dart';
import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/auth/presentation/state/auth_state.dart';
import '../../../../core/calendar/presentation/providers/calendar_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../features/calendar/presentation/screens/calendar_screen.dart';
import '../../../../features/settings/presentation/screens/settings_screen.dart';
import '../../../ai_insights/presentation/screens/ai_insights_screen.dart';
import '../../../backup/presentation/providers/backup_providers.dart';
import '../../../notion_sync/presentation/providers/notion_providers.dart';
import '../../../shared_projects/presentation/providers/shared_projects_providers.dart';
import '../../../shared_projects/presentation/screens/invitations_screen.dart';
import '../../domain/entities/task.dart';
import '../providers/providers.dart';
import '../state/tasks_state.dart';
import '../widgets/edit_task_sheet.dart';
import '../widgets/empty_tasks_widget.dart';
import '../widgets/project_selector_sheet.dart';
import '../widgets/sort_filter_bar.dart';
import '../widgets/task_list_item.dart';
import '../widgets/voice_overlay.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  late final Timer _recurrenceTimer;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _recurrenceTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => ref.read(tasksProvider.notifier).createDueRecurringTasks(),
    );
    WidgetsBinding.instance.addObserver(this);
    // Open voice overlay if launched from home screen widget
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkWidgetLaunch());
  }

  void _checkWidgetLaunch() {
    final launched = ref.read(widgetLaunchProvider);
    if (launched && mounted) {
      ref.read(widgetLaunchProvider.notifier).state = false;
      _openVoiceInput(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recurrenceTimer.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(tasksProvider.notifier).createDueRecurringTasks();
      ref.read(tasksProvider.notifier).triggerCalendarSync();
      ref.read(notionSyncProvider.notifier).sync();
      ref.read(backupProvider.notifier).maybeAutoBackup();
      // Widget tap while app was backgrounded sets this flag
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkWidgetLaunch());
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasksState = ref.watch(tasksProvider);
    final theme = Theme.of(context);
    // Keeps automatic sync alive while the task list is open.
    ref.listen(notionSyncProvider, (_, __) {});

    ref.listen<TasksState>(tasksProvider, (prev, next) {
      if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            action: SnackBarAction(
              label: 'Dismiss',
              onPressed: () => ref.read(tasksProvider.notifier).clearError(),
            ),
          ),
        );
      }

      // AI detected an unknown project name — show create dialog
      if (next.pendingProjectName != null &&
          next.pendingProjectName != prev?.pendingProjectName &&
          mounted) {
        _showPendingProjectDialog(next.pendingProjectName!);
      }
    });

    // Trigger sync when user signs in
    ref.listen<AuthState>(authStateProvider, (prev, next) {
      if (next.status == AuthStatus.authenticated &&
          prev?.status != AuthStatus.authenticated) {
        ref.read(tasksProvider.notifier).triggerCalendarSync();
      }
    });

    // Trigger sync when connection is restored
    ref.listen<AsyncValue<bool>>(connectivityProvider, (prev, next) {
      final wasOnline = prev?.valueOrNull ?? false;
      final isOnline = next.valueOrNull ?? false;
      if (!wasOnline && isOnline) {
        ref.read(authStateProvider.notifier).retrySilentSignIn();
        ref.read(notionSyncProvider.notifier).sync();
        ref.read(tasksProvider.notifier).triggerCalendarSync();
      }
    });

    // Only what is visible can be changed, so nothing hidden gets deleted.
    final visible = tasksState.isLoading
        ? <String>{}
        : _searched(tasksState).map((t) => t.id).toSet();
    final selected = _selectedIds.intersection(visible);
    final selecting = selected.isNotEmpty;

    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clearSelection();
      },
      child: Scaffold(
        appBar: selecting
            ? _buildSelectionBar(tasksState, selected, visible)
            : _buildAppBar(theme, tasksState),
        body: _buildBody(tasksState, selected),
        floatingActionButton: selecting
            ? null
            : _BottomActions(
                onAddTap: () => _openManualInput(context),
                onMicTap: () => _openVoiceInput(context),
              ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      ),
    );
  }

  List<Task> _searched(TasksState state) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return state.displayedTasks;
    return state.displayedTasks
        .where((task) => task.title.toLowerCase().contains(query))
        .toList();
  }

  void _clearSelection() => setState(_selectedIds.clear);

  PreferredSizeWidget _buildSelectionBar(
    TasksState state,
    Set<String> selected,
    Set<String> visible,
  ) {
    final info = ref.watch(trackerInfoProvider(state.currentProjectId));
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close_rounded),
        tooltip: 'Cancel selection',
        onPressed: _clearSelection,
      ),
      title: Text('${selected.length} selected'),
      actions: [
        IconButton(
          icon: const Icon(Icons.select_all_rounded),
          tooltip: 'Select all',
          onPressed: () => setState(() => _selectedIds.addAll(visible)),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.flag_outlined),
          tooltip: 'Set status',
          onSelected: (status) {
            ref.read(tasksProvider.notifier).setStatus(
                  selected,
                  status,
                  done: info.isDone(status),
                );
            _clearSelection();
          },
          itemBuilder: (_) => [
            for (final s in info.choices)
              PopupMenuItem(value: s.name, child: Text(s.name)),
          ],
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded),
          tooltip: 'Delete',
          onPressed: () => _deleteSelected(selected),
        ),
      ],
    );
  }

  Future<void> _deleteSelected(Set<String> ids) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          ids.length == 1 ? 'Delete task?' : 'Delete ${ids.length} tasks?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _clearSelection();
    await ref.read(tasksProvider.notifier).deleteTasks(ids);
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme, TasksState state) {
    // Keep sharedProjectsProvider alive for invitation listening + task sync.
    final pendingInvitationsCount = ref.watch(
      sharedProjectsProvider.select((s) => s.pendingInvitations.length),
    );

    final projects = ref.watch(projectsProvider).projects;
    final currentProject = projects.isEmpty
        ? null
        : projects.where((p) => p.id == state.currentProjectId).firstOrNull ??
            projects.first;

    final completed = state.tasks
        .where((t) => t.isCompleted && t.projectId == state.currentProjectId)
        .length;
    final total =
        state.tasks.where((t) => t.projectId == state.currentProjectId).length;

    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _openProjectSelector(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  currentProject?.name ?? 'AudioNotes',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.expand_more_rounded,
                  size: 20,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
          if (total > 0)
            Text(
              '$completed / $total completed',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                fontWeight: FontWeight.w400,
              ),
            ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.calendar_month_outlined),
          tooltip: 'Calendar view',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const CalendarScreen(),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.auto_awesome_outlined),
          tooltip: 'AI Insights',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const AIInsightsScreen(),
            ),
          ),
        ),
        Badge(
          isLabelVisible: pendingInvitationsCount > 0,
          label: Text('$pendingInvitationsCount'),
          child: IconButton(
            icon: const Icon(Icons.mail_outline_rounded),
            tooltip: 'Invitations',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const InvitationsScreen(),
              ),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: 'Settings',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const SettingsScreen(),
            ),
          ),
        ),
        PopupMenuButton<TaskSort>(
          icon: const Icon(Icons.sort_rounded),
          tooltip: 'Sort tasks',
          initialValue: state.sort,
          onSelected: (sort) => ref.read(tasksProvider.notifier).setSort(sort),
          itemBuilder: (ctx) => TaskSort.values
              .map((s) => PopupMenuItem(value: s, child: Text(s.label)))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildBody(TasksState state, Set<String> selected) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final currentProjectTasks = state.tasks
        .where((t) => t.projectId == state.currentProjectId)
        .toList();

    // Truly empty (no tasks at all)
    if (state.tasks.isEmpty) {
      return const EmptyTasksWidget();
    }

    // No tasks in this project
    if (currentProjectTasks.isEmpty) {
      return _EmptyProjectWidget(
        onAddTask: () => _openManualInput(context),
      );
    }

    final query = _searchController.text.trim();
    final searchedTasks = _searched(state);

    return Column(
      children: [
        if (state.isAddingTask)
          LinearProgressIndicator(
            minHeight: 2,
            color: Theme.of(context).colorScheme.primary,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search tasks',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withValues(alpha: 0.6),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
        SortFilterBar(
          selectedFilter: state.filter,
          onFilterChanged: (f) => ref.read(tasksProvider.notifier).setFilter(f),
        ),
        Expanded(
          child: searchedTasks.isEmpty
              ? Center(
                  child: Text(
                    query.isEmpty
                        ? 'No tasks match this filter'
                        : 'No tasks match your search',
                    style: GoogleFonts.inter(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.45),
                    ),
                  ),
                )
              : _TaskList(
                  tasks: searchedTasks,
                  selected: selected,
                  onSelect: (id) => setState(() {
                    // Drop ids that a filter or sync has hidden meanwhile.
                    _selectedIds.retainAll(selected);
                    if (!_selectedIds.remove(id)) _selectedIds.add(id);
                  }),
                ),
        ),
      ],
    );
  }

  void _openProjectSelector(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const ProjectSelectorSheet(),
    );
  }

  void _openVoiceInput(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: VoiceOverlay(
          onTaskCreated: (text) {
            ref.read(tasksProvider.notifier).addTask(text);
          },
        ),
      ),
    );
  }

  void _openManualInput(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const EditTaskSheet(),
    );
  }

  Future<void> _showPendingProjectDialog(String projectName) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('New project detected'),
        content: Text('Add «$projectName» as a new project?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(tasksProvider.notifier).dismissPendingTask();
            },
            child: const Text('Use current'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(tasksProvider.notifier).confirmPendingTaskCreateProject(
                    projectName,
                    0,
                  );
              // Reload projects list so new project appears
              ref.read(projectsProvider.notifier).loadProjects();
            },
            child: Text('Create «$projectName»'),
          ),
        ],
      ),
    );
  }
}

void _showEditDialog(BuildContext context, Task task) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => EditTaskSheet(task: task),
  );
}

class _TaskList extends ConsumerWidget {
  final List<Task> tasks;

  final Set<String> selected;
  final void Function(String id) onSelect;

  const _TaskList({
    required this.tasks,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.separated(
      padding: const EdgeInsets.only(
        top: 12,
        left: 16,
        right: 16,
        bottom: 110,
      ),
      itemCount: tasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final task = tasks[index];
        return TaskListItem(
          key: ValueKey(task.id),
          task: task,
          selecting: selected.isNotEmpty,
          selected: selected.contains(task.id),
          onSelect: () => onSelect(task.id),
          info: ref.watch(trackerInfoProvider(task.projectId)),
          onToggle: () => ref.read(tasksProvider.notifier).toggleTask(task),
          onDelete: () => ref.read(tasksProvider.notifier).deleteTask(task),
          onEdit: () => _showEditDialog(context, task),
          onToggleSubtask: (subtask) =>
              ref.read(tasksProvider.notifier).toggleSubtask(task, subtask),
        );
      },
    );
  }
}

class _EmptyProjectWidget extends StatelessWidget {
  final VoidCallback onAddTask;

  const _EmptyProjectWidget({required this.onAddTask});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.folder_open_rounded,
            size: 64,
            color: theme.colorScheme.outline.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'No tasks in this project',
            style: GoogleFonts.inter(
              fontSize: 16,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onAddTask,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add task'),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}

class _BottomActions extends StatelessWidget {
  final VoidCallback onAddTap;
  final VoidCallback onMicTap;

  const _BottomActions({required this.onAddTap, required this.onMicTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _ActionFab(
          icon: Icons.add_rounded,
          onTap: onAddTap,
        ),
        const SizedBox(width: 20),
        _ActionFab(
          icon: Icons.mic_rounded,
          onTap: onMicTap,
          isPrimary: true,
          animated: true,
        ),
      ],
    );
  }
}

class _ActionFab extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isPrimary;
  final bool animated;

  const _ActionFab({
    required this.icon,
    required this.onTap,
    this.isPrimary = false,
    this.animated = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = isPrimary
        ? theme.colorScheme.primary
        : theme.colorScheme.secondaryContainer;
    final fgColor = isPrimary
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSecondaryContainer;
    final double size =
        isPrimary ? AppConstants.fabSize : AppConstants.fabSize - 16;

    final fab = GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bgColor,
          boxShadow: [
            BoxShadow(
              color: bgColor.withValues(alpha: 0.35),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(
          icon,
          size: isPrimary ? 32 : 24,
          color: fgColor,
        ),
      ),
    );

    if (animated) {
      return fab.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(
            begin: 1.0,
            end: 1.04,
            duration: 1200.ms,
            curve: Curves.easeInOut,
          );
    }
    return fab;
  }
}
