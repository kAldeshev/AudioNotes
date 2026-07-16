import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../domain/entities/task.dart';
import '../providers/providers.dart';
import '../state/tasks_state.dart';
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
      floatingActionButton: _MicFab(onTap: () => _openVoiceInput(context)),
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
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: 'Add task manually',
          onPressed: () => _openManualInput(context),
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
                textCapitalization: TextCapitalization.sentences,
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

void _showEditDialog(BuildContext context, WidgetRef ref, Task task) {
  final controller = TextEditingController(text: task.title);
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Edit task'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        textCapitalization: TextCapitalization.sentences,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            ref.read(tasksProvider.notifier).editTask(task, controller.text);
            Navigator.pop(ctx);
          },
          child: const Text('Save'),
        ),
      ],
    ),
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
          onEdit: () => _showEditDialog(context, ref, task),
          onToggleSubtask: (subtask) =>
              ref.read(tasksProvider.notifier).toggleSubtask(task, subtask),
        );
      },
    );
  }
}

class _MicFab extends StatelessWidget {
  final VoidCallback onTap;

  const _MicFab({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: theme.colorScheme.primary,
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.primary.withValues(alpha: 0.35),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(
          Icons.mic_rounded,
          size: 32,
          color: theme.colorScheme.onPrimary,
        ),
      ),
    )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scaleXY(
          begin: 1.0,
          end: 1.04,
          duration: 1200.ms,
          curve: Curves.easeInOut,
        );
  }
}
