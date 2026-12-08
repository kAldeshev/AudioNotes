import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../tasks/presentation/providers/providers.dart';
import '../providers/ai_insights_providers.dart';
import '../state/ai_insights_state.dart';
import '../widgets/ai_message_bubble.dart';
import '../widgets/suggested_questions_widget.dart';
import 'ai_history_screen.dart';

class AIInsightsScreen extends ConsumerStatefulWidget {
  const AIInsightsScreen({super.key});

  @override
  ConsumerState<AIInsightsScreen> createState() => _AIInsightsScreenState();
}

class _AIInsightsScreenState extends ConsumerState<AIInsightsScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiInsightsProvider);
    final settings = ref.watch(aiSettingsProvider);
    final theme = Theme.of(context);

    ref.listen<AIInsightsState>(aiInsightsProvider, (prev, next) {
      if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: theme.colorScheme.error,
          ),
        );
        ref.read(aiInsightsProvider.notifier).clearError();
      }
      if (next.messages.length > (prev?.messages.length ?? 0)) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('AI Insights')),
        actions: [
          if (settings.historyEnabled)
            IconButton(
              icon: const Icon(Icons.history_outlined),
              tooltip: tr('History'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const AIHistoryScreen(),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: tr('New conversation'),
            onPressed: () =>
                ref.read(aiInsightsProvider.notifier).startNewConversation(),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!settings.isEnabled)
            MaterialBanner(
              content: Text(
                tr('AI Insights is disabled. Enable it in Settings → AI Insights.'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr('Go back')),
                ),
              ],
            ),
          Expanded(
            child: state.isEmpty
                ? SuggestedQuestionsWidget(
                    onSelected: _submit,
                  )
                : _buildMessageList(state, theme),
          ),
          _buildInputBar(state, theme),
        ],
      ),
    );
  }

  Widget _buildMessageList(AIInsightsState state, ThemeData theme) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: state.messages.length + (state.isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == state.messages.length) {
          return _LoadingBubble(theme: theme);
        }
        return AIMessageBubble(message: state.messages[index]);
      },
    );
  }

  Widget _buildInputBar(AIInsightsState state, ThemeData theme) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr('Ask about your tasks…'),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                onSubmitted: _submit,
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed:
                  state.isLoading ? null : () => _submit(_controller.text),
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }

  void _submit(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _controller.clear();
    final tasks = ref.read(tasksProvider).tasks;
    final projects = ref.read(projectsProvider).projects;
    ref.read(aiInsightsProvider.notifier).sendMessage(trimmed, tasks, projects);
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }
}

class _LoadingBubble extends StatelessWidget {
  const _LoadingBubble({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: SizedBox(
          width: 40,
          child: LinearProgressIndicator(
            borderRadius: BorderRadius.circular(4),
            color: theme.colorScheme.primary,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.2),
          ),
        ),
      ),
    );
  }
}
