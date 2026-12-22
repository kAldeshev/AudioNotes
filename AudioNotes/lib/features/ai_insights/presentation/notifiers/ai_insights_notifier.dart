import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';
import '../../data/providers/ai_provider_factory.dart';
import '../../data/services/ai_response_formatter.dart';
import '../../data/services/prompt_repository.dart';
import '../../data/services/task_context_builder.dart';
import '../../domain/entities/ai_conversation.dart';
import '../../domain/entities/ai_message.dart';
import '../../domain/entities/ai_settings.dart';
import '../../domain/repositories/ai_conversation_repository.dart';
import '../state/ai_insights_state.dart';

class AIInsightsNotifier extends StateNotifier<AIInsightsState> {
  AIInsightsNotifier({
    required AIConversationRepository conversationRepo,
    required AISettings initialSettings,
    this.onHistoryChanged,
  })  : _conversationRepo = conversationRepo,
        _settings = initialSettings,
        super(const AIInsightsState());

  final AIConversationRepository _conversationRepo;
  final void Function()? onHistoryChanged;
  AISettings _settings;

  static const _uuid = Uuid();

  Future<void> sendMessage(
    String text,
    List<Task> tasks,
    List<Project> projects,
  ) async {
    if (!_settings.isEnabled) {
      state = state.copyWith(
        errorMessage: tr('AI Insights is disabled. Enable it in Settings.'),
      );
      return;
    }

    final userMsg = AIMessage(
      id: _uuid.v4(),
      role: AIRole.user,
      content: text,
      timestamp: DateTime.now(),
    );

    if (!PromptRepository.isTaskRelated(text)) {
      final offTopicMsg = AIMessage(
        id: _uuid.v4(),
        role: AIRole.assistant,
        content: PromptRepository.offTopicResponse,
        timestamp: DateTime.now(),
      );
      final updatedMessages = [...state.messages, userMsg, offTopicMsg];
      state = state.copyWith(messages: updatedMessages);
      if (_settings.historyEnabled) {
        await _persistConversationSafely(updatedMessages);
      }
      return;
    }

    final history = recentHistory(state.messages);
    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isLoading: true,
      errorMessage: null,
    );

    if (_settings.historyEnabled) {
      await _persistConversationSafely(state.messages);
    }

    try {
      final provider = AIProviderFactory.create(_settings);
      final contextJson =
          TaskContextBuilder.build(tasks, projects, text, DateTime.now());
      final systemPrompt = PromptRepository.systemPrompt(contextJson);

      final rawResponse = await provider.query(
        systemPrompt: systemPrompt,
        userMessage: text,
        conversationHistory: history,
      );

      final assistantMsg = AIMessage(
        id: _uuid.v4(),
        role: AIRole.assistant,
        content: AIResponseFormatter.format(rawResponse),
        timestamp: DateTime.now(),
      );

      final updatedMessages = [...state.messages, assistantMsg];
      state = state.copyWith(
        messages: updatedMessages,
        isLoading: false,
      );

      if (_settings.historyEnabled) {
        await _persistConversationSafely(updatedMessages);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(e.toString()),
      );
    }
  }

  /// The last messages before the current question. The list starts with the
  /// user, as some APIs require.
  static List<AIMessage> recentHistory(List<AIMessage> messages) {
    final start = messages.length > 10 ? messages.length - 10 : 0;
    return messages
        .skip(start)
        .skipWhile((m) => m.role != AIRole.user)
        .toList();
  }

  Future<void> _persistConversationSafely(List<AIMessage> messages) async {
    try {
      await _persistConversation(messages);
    } catch (_) {
      state = state.copyWith(
        errorMessage: tr('Conversation history could not be saved.'),
      );
    }
  }

  Future<void> _persistConversation(List<AIMessage> messages) async {
    final now = DateTime.now();
    final firstUserMsg = messages.firstWhere(
      (m) => m.role == AIRole.user,
      orElse: () => messages.first,
    );
    final title = firstUserMsg.content.length > 50
        ? '${firstUserMsg.content.substring(0, 50)}…'
        : firstUserMsg.content;

    final conversationId = state.conversationId;
    if (conversationId == null) {
      final id = _uuid.v4();
      await _conversationRepo.save(AIConversation(
        id: id,
        title: title,
        messages: messages,
        createdAt: now,
        updatedAt: now,
      ));
      state = state.copyWith(conversationId: id);
    } else {
      final existing = await _conversationRepo.load(conversationId);
      final conversation = AIConversation(
        id: conversationId,
        title: title,
        messages: messages,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      if (existing == null) {
        await _conversationRepo.save(conversation);
      } else {
        await _conversationRepo.update(conversation);
      }
    }
    onHistoryChanged?.call();
  }

  void startNewConversation() {
    state = const AIInsightsState();
  }

  void updateSettings(AISettings updated) {
    _settings = updated;
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }

  String _formatError(String raw) {
    if (raw.contains('Invalid API key')) {
      return tr('Invalid API key. Check Settings → AI Insights.');
    }
    if (raw.contains('Rate limit')) {
      return tr('Rate limit reached. Please wait a moment.');
    }
    if (raw.contains('unavailable') || raw.contains('500')) {
      return tr('AI service unavailable. Please try again.');
    }
    if (raw.contains('TimeoutException') || raw.contains('timed out')) {
      return tr('Request timed out. Please try again.');
    }
    if (raw.contains('No response')) {
      return tr('No response received. Please try again.');
    }
    return tr('Something went wrong. Please try again.');
  }
}
