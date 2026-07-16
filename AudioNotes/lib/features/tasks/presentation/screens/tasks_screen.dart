import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/task.dart';
import '../providers/providers.dart';
import '../state/tasks_state.dart';
import '../widgets/edit_task_sheet.dart';
import '../widgets/empty_tasks_widget.dart';
import '../widgets/sort_filter_bar.dart';
import '../widgets/task_list_item.dart';
import '../widgets/voice_overlay.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  @override
  Widget build(BuildContext context) {
    final tasksState = ref.watch(tasksProvider);
    final theme = Theme.of(context);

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
    });

    return Scaffold(
      appBar: _buildAppBar(theme, tasksState),
      body: _buildBody(tasksState),
      floatingActionButton: _BottomActions(
        onAddTap: () => _openManualInput(context),
        onMicTap: () => _openVoiceInput(context),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme, TasksState state) {
    final completed = state.tasks.where((t) => t.isCompleted).length;
    final total = state.tasks.length;

    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('AudioNotes'),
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

  Widget _buildBody(TasksState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.tasks.isEmpty) {
      return const EmptyTasksWidget();
    }

    final displayed = state.displayedTasks;

    return Column(
      children: [
        if (state.isAddingTask)
          LinearProgressIndicator(
            minHeight: 2,
            color: Theme.of(context).colorScheme.primary,
          ),
        SortFilterBar(
          selectedFilter: state.filter,
          onFilterChanged: (f) =>
              ref.read(tasksProvider.notifier).setFilter(f),
        ),
        Expanded(
          child: displayed.isEmpty
              ? Center(
                  child: Text(
                    'No tasks match this filter',
                    style: GoogleFonts.inter(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.45),
                    ),
                  ),
                )
              : _TaskList(tasks: displayed),
        ),
      ],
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
    final controller = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('New task', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Task description…',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submitManualTask(ctx, controller),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _submitManualTask(ctx, controller),
                    child: const Text('Add task'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _submitManualTask(BuildContext ctx, TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    ref.read(tasksProvider.notifier).addTask(text);
    Navigator.pop(ctx);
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

  const _TaskList({required this.tasks});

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
      return fab
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .scaleXY(
            begin: 1.0,
            end: 1.04,
            duration: 1200.ms,
            curve: Curves.easeInOut,
          );
    }
    return fab;
  }
}
