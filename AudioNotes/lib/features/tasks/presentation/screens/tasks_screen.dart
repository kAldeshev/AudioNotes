import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/domain/entities/auth_status.dart';
import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/auth/presentation/state/auth_state.dart';
import '../../../../core/calendar/presentation/providers/calendar_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/design/motion.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../features/calendar/presentation/screens/calendar_screen.dart';
import '../../../../features/settings/presentation/screens/settings_screen.dart';
import '../../../ai_insights/presentation/screens/ai_insights_screen.dart';
import '../../../backup/presentation/providers/backup_providers.dart';
import '../../../notion_sync/domain/entities/tracker_info.dart';
import '../../../notion_sync/presentation/providers/notion_providers.dart';
import '../../../shared_projects/presentation/providers/shared_projects_providers.dart';
import '../../../shared_projects/presentation/screens/invitations_screen.dart';
import '../../../tutorial/presentation/tutorial_overlay.dart';
import '../../../tutorial/presentation/tutorial_progress.dart';
import '../../domain/entities/task.dart';
import '../providers/providers.dart';
import '../state/tasks_state.dart';
import '../widgets/edit_task_sheet.dart';
import '../widgets/empty_tasks_widget.dart';
import '../widgets/project_selector_sheet.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/sort_filter_bar.dart';
import '../widgets/sync_status_indicator.dart';
import '../widgets/task_list_item.dart';
import '../widgets/update_banner.dart';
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

  // Targets of the guided tour.
  final _micKey = GlobalKey();
  final _addKey = GlobalKey();
  final _firstTaskKey = GlobalKey();
  final _filtersKey = GlobalKey();
  final _sortKey = GlobalKey();
  final _projectKey = GlobalKey();
  final _calendarKey = GlobalKey();
  final _settingsKey = GlobalKey();
  late final int _launchStage;
  int? _tasksAtStageEnd;
  bool _tutorialShowing = false;

  @override
  void initState() {
    super.initState();
    _recurrenceTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => ref.read(tasksProvider.notifier).createDueRecurringTasks(),
    );
    WidgetsBinding.instance.addObserver(this);
    _launchStage = ref.read(tutorialProgressProvider).stage;
    // Open the input a home screen widget asked for
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkWidgetLaunch();
      _scheduleTutorial();
    });
  }

  void _scheduleTutorial() => Future<void>.delayed(
        const Duration(milliseconds: 800),
        _maybeShowTutorial,
      );

  /// Shows the next part of the tour: the first part right away, each next
  /// one after the user adds a task or on a later launch.
  Future<void> _maybeShowTutorial() async {
    if (!mounted || _tutorialShowing || _selectedIds.isNotEmpty) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final state = ref.read(tasksProvider);
    if (state.isLoading) return;
    final progress = ref.read(tutorialProgressProvider);
    final stage = progress.stage;
    if (stage >= TutorialProgress.mainStages) return;
    final count = state.tasks.length;
    final hasTasks =
        state.tasks.any((t) => t.projectId == state.currentProjectId);
    final due = progress.replay ||
        stage == 0 ||
        _launchStage >= stage ||
        count > (_tasksAtStageEnd ?? count);
    if (!due || (stage == 1 && !hasTasks)) return;

    final steps = progress.replay
        ? [
            for (var s = stage; s < TutorialProgress.mainStages; s++)
              ..._tutorialStage(s),
          ]
        : _tutorialStage(stage);
    _tutorialShowing = true;
    final finished = await showTutorial(context, steps);
    _tutorialShowing = false;
    if (!finished) {
      await progress.skipAll();
    } else {
      await progress
          .setStage(progress.replay ? TutorialProgress.mainStages : stage + 1);
      progress.replay = false;
    }
    _tasksAtStageEnd = ref.read(tasksProvider).tasks.length;
  }

  List<TutorialStep> _tutorialStage(int stage) => switch (stage) {
        0 => [
            TutorialStep(
              target: _micKey,
              title: tr('Add a task by voice'),
              text: tr('Tap the microphone and say what to do. Add a due date, '
                  'priority, project or repeat in the same sentence: the '
                  'recording window shows which words to use.'),
            ),
            TutorialStep(
              target: _addKey,
              title: tr('Or type it'),
              text: tr('The plus button opens the full form: description, '
                  'status, due date, reminder, repeat and subtasks.'),
            ),
          ],
        1 => [
            TutorialStep(
              target: _firstTaskKey,
              title: tr('Work with a task'),
              text: tr('Tap the circle to complete the task. Tap the card to '
                  'show its subtasks, the pencil to edit it, or swipe it '
                  'left to delete.'),
            ),
            TutorialStep(
              target: _firstTaskKey,
              gesture: tr('Press and hold'),
              title: tr('Change several at once'),
              text:
                  tr('Press and hold a task to select it, then tap the others. '
                      'Set a status for all of them or delete them together.'),
            ),
            TutorialStep(
              target: _filtersKey,
              title: tr('Filter the list'),
              text:
                  tr('Show tasks by priority, status or due date. With Notion '
                      'connected, the names come from your database.'),
            ),
            TutorialStep(
              target: _sortKey,
              title: tr('Sort'),
              text: tr('Order tasks by date, priority, title or when they were '
                  'finished.'),
            ),
          ],
        _ => [
            TutorialStep(
              target: _projectKey,
              title: tr('Projects'),
              text: tr(
                  'Tap the project name to switch projects or create a new '
                  'one. Each project can sync with its own Notion database.'),
            ),
            TutorialStep(
              target: _calendarKey,
              title: tr('Calendar'),
              text: tr('See your tasks day by day.'),
            ),
            TutorialStep(
              target: _settingsKey,
              title: tr('Sync and settings'),
              text:
                  tr('Connect Google Calendar, Notion and Google Drive backups '
                      'here. The tour continues when you open it.'),
            ),
          ],
      };

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
    _scheduleTutorial();
  }

  void _checkWidgetLaunch() {
    final launch = ref.read(widgetLaunchProvider);
    if (launch == null || !mounted) return;
    ref.read(widgetLaunchProvider.notifier).state = null;
    switch (launch) {
      case WidgetLaunch.voice:
        _openVoiceInput(context);
      case WidgetLaunch.oneLine:
        _openOneLineInput(context);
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
    // A widget tap may arrive after the app is already resumed.
    ref.listen<WidgetLaunch?>(widgetLaunchProvider, (_, next) {
      if (next != null) {
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _checkWidgetLaunch());
      }
    });

    ref.listen<TasksState>(tasksProvider, (prev, next) {
      if (prev?.tasks.length != next.tasks.length ||
          prev?.isLoading != next.isLoading) {
        _scheduleTutorial();
      }
      if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            action: SnackBarAction(
              label: tr('Dismiss'),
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
        body: Column(
          children: [
            const UpdateBanner(),
            Expanded(child: _buildBody(tasksState, selected)),
          ],
        ),
        floatingActionButton: selecting
            ? null
            : _BottomActions(
                addKey: _addKey,
                micKey: _micKey,
                showAdd: ref.watch(manualInputEnabledProvider),
                showMic: ref.watch(voiceInputEnabledProvider),
                showLine: ref.watch(oneLineInputEnabledProvider),
                onAddTap: () => _openManualInput(context),
                onLineTap: () => _openOneLineInput(context),
                onMicTap: () => _openVoiceInput(context),
              ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      ),
    );
  }

  List<Task> _searched(TasksState state) {
    final query = _searchController.text.trim().toLowerCase();
    final tasks = state.visibleTasks(_trackerInfo(state));
    if (query.isEmpty) return tasks;
    return tasks
        .where((task) => task.title.toLowerCase().contains(query))
        .toList();
  }

  TrackerInfo _trackerInfo(TasksState state) =>
      ref.watch(trackerInfoProvider(state.currentProjectId));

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
        tooltip: tr('Cancel selection'),
        onPressed: _clearSelection,
      ),
      title: Text(tr('{0} selected', {'0': selected.length})),
      actions: [
        IconButton(
          icon: const Icon(Icons.select_all_rounded),
          tooltip: tr('Select all'),
          onPressed: () => setState(() => _selectedIds.addAll(visible)),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.flag_outlined),
          tooltip: tr('Set status'),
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
          tooltip: tr('Delete'),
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
          ids.length == 1
              ? tr('Delete task?')
              : tr('Delete {0} tasks?', {'0': ids.length}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Delete')),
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
            key: _projectKey,
            onTap: () => _openProjectSelector(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  currentProject?.name ?? tr('AudioNotes'),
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
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (total > 0) ...[
                Text(
                  tr('{0} / {1} completed', {'0': completed, '1': total}),
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              const Flexible(child: SyncStatusIndicator()),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          key: _calendarKey,
          icon: const Icon(Icons.calendar_month_outlined),
          tooltip: tr('Calendar view'),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const CalendarScreen(),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.auto_awesome_outlined),
          tooltip: tr('AI Insights'),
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
            tooltip: tr('Invitations'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const InvitationsScreen(),
              ),
            ),
          ),
        ),
        IconButton(
          key: _settingsKey,
          icon: const Icon(Icons.settings_outlined),
          tooltip: tr('Settings'),
          onPressed: _openSettings,
        ),
        PopupMenuButton<TaskSort>(
          key: _sortKey,
          icon: const Icon(Icons.sort_rounded),
          tooltip: tr('Sort tasks'),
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
              hintText: tr('Search tasks'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('Clear search'),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
        TaskFilterBar(
          key: _filtersKey,
          state: state,
          info: _trackerInfo(state),
          onPriorityChanged: (p) =>
              ref.read(tasksProvider.notifier).setPriorityFilter(p),
          onStatusChanged: (s) =>
              ref.read(tasksProvider.notifier).setStatusFilter(s),
          onDueChanged: (d) => ref.read(tasksProvider.notifier).setDueFilter(d),
        ),
        Expanded(
          child: searchedTasks.isEmpty
              ? Center(
                  child: Text(
                    query.isEmpty
                        ? tr('No tasks match these filters')
                        : tr('No tasks match your search'),
                    style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.45),
                    ),
                  ),
                )
              : _TaskList(
                  tasks: searchedTasks,
                  manual: state.sort == TaskSort.manual,
                  firstKey: _firstTaskKey,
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
      sheetAnimationStyle: AppMotion.sheet,
      builder: (_) => const ProjectSelectorSheet(),
    );
  }

  void _openVoiceInput(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: AppMotion.sheet,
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

  void _openOneLineInput(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: AppMotion.sheet,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: QuickAddSheet(
          onSubmit: (text) => ref.read(tasksProvider.notifier).addTask(text),
        ),
      ),
    );
  }

  void _openManualInput(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: AppMotion.sheet,
      builder: (_) => const EditTaskSheet(),
    );
  }

  Future<void> _showPendingProjectDialog(String projectName) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(tr('New project detected')),
        content: Text(tr('Add «{0}» as a new project?', {'0': projectName})),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(tasksProvider.notifier).dismissPendingTask();
            },
            child: Text(tr('Use current')),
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
            child: Text(tr('Create «{0}»', {'0': projectName})),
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
    sheetAnimationStyle: AppMotion.sheet,
    builder: (_) => EditTaskSheet(task: task),
  );
}

class _TaskList extends ConsumerWidget {
  final List<Task> tasks;

  /// Shows drag handles to reorder the tasks.
  final bool manual;

  final Set<String> selected;
  final void Function(String id) onSelect;

  /// Marks the first card for the guided tour.
  final GlobalKey firstKey;

  const _TaskList({
    required this.tasks,
    this.manual = false,
    required this.firstKey,
    required this.selected,
    required this.onSelect,
  });

  static const _padding = EdgeInsets.only(
    top: 10,
    left: 16,
    right: 16,
    bottom: 120,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget card(Task task) => TaskListItem(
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

    if (manual) return _reorderable(context, ref, card);

    return ScrollEdgeFade(
      child: ListView.separated(
        padding: _padding,
        itemCount: tasks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = card(tasks[index]);
          return index == 0 ? KeyedSubtree(key: firstKey, child: item) : item;
        },
      ),
    );
  }

  /// The list with a handle on each card: long press still selects, so
  /// dragging starts from the handle.
  Widget _reorderable(
    BuildContext context,
    WidgetRef ref,
    Widget Function(Task) card,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return ScrollEdgeFade(
      child: ReorderableListView.builder(
        padding: _padding,
        buildDefaultDragHandles: false,
        itemCount: tasks.length,
        // newIndex already accounts for the removed item.
        onReorderItem: (oldIndex, newIndex) =>
            ref.read(tasksProvider.notifier).reorder(
          [for (final t in tasks) t.id],
          oldIndex,
          newIndex,
        ),
        proxyDecorator: (child, _, animation) => AnimatedBuilder(
          animation: animation,
          builder: (context, child) => Transform.scale(
            scale: 1 + 0.03 * Curves.easeOut.transform(animation.value),
            child: Material(
              color: Colors.transparent,
              elevation: 8 * animation.value,
              shadowColor: Colors.black.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(18),
              child: child,
            ),
          ),
          child: child,
        ),
        itemBuilder: (context, index) {
          final task = tasks[index];
          final row = Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(child: card(task)),
                ReorderableDragStartListener(
                  index: index,
                  child: Semantics(
                    label: tr('Drag to reorder'),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 12, 0, 12),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
          return KeyedSubtree(
            key: ValueKey('order-${task.id}'),
            child: index == 0 ? KeyedSubtree(key: firstKey, child: row) : row,
          );
        },
      ),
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
            tr('No tasks in this project'),
            style: TextStyle(
              fontSize: 16,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onAddTask,
            icon: const Icon(Icons.add_rounded),
            label: Text(tr('Add task')),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}

class _BottomActions extends StatelessWidget {
  final VoidCallback onAddTap;
  final VoidCallback onMicTap;
  final VoidCallback onLineTap;
  final GlobalKey addKey;
  final GlobalKey micKey;
  final bool showAdd;
  final bool showMic;
  final bool showLine;

  const _BottomActions({
    required this.onAddTap,
    required this.onMicTap,
    required this.onLineTap,
    required this.addKey,
    required this.micKey,
    this.showAdd = true,
    this.showMic = true,
    this.showLine = true,
  });

  @override
  Widget build(BuildContext context) {
    // Settings keep at least one way on; if all are off anyway, show all.
    final none = !showAdd && !showMic && !showLine;
    final add = none || showAdd;
    final mic = none || showMic;
    final line = none || showLine;
    // The main button: voice, else one line, else the form.
    final primaryLine = line && !mic;
    final primaryAdd = add && !mic && !line;

    final buttons = [
      if (add)
        _ActionFab(
          key: addKey,
          icon: Icons.add_rounded,
          label: tr('Add task'),
          onTap: onAddTap,
          isPrimary: primaryAdd,
        ),
      if (mic)
        _ActionFab(
          key: micKey,
          icon: Icons.mic_rounded,
          label: tr('Add task by voice'),
          onTap: onMicTap,
          isPrimary: true,
        ),
      if (line)
        _ActionFab(
          icon: Icons.short_text_rounded,
          label: tr('Add task in one line'),
          onTap: onLineTap,
          isPrimary: primaryLine,
        ),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(width: 20),
          buttons[i],
        ],
      ],
    );
  }
}

class _ActionFab extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  const _ActionFab({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bgColor = isPrimary ? scheme.primary : theme.cardTheme.color!;
    final fgColor = isPrimary ? scheme.onPrimary : scheme.primary;
    final double size =
        isPrimary ? AppConstants.fabSize : AppConstants.fabSize - 18;

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          pressedScale: 0.92,
          // The shadow sits outside the button, so nothing clips it to a
          // square.
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: (isPrimary ? bgColor : Colors.black)
                      .withValues(alpha: isPrimary ? 0.28 : 0.08),
                  blurRadius: isPrimary ? 24 : 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              color: bgColor,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Icon(
                    icon,
                    size: isPrimary ? 32 : 24,
                    color: fgColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
