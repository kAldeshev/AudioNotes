import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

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
  })  : _conversationRepo = conversationRepo,
        _settings = initialSettings,
        super(const AIInsightsState());

  final AIConversationRepository _conversationRepo;
  AISettings _settings;

  static const _uuid = Uuid();

  Future<void> sendMessage(
    String text,
    List<Task> tasks,
    List<Project> projects,
  ) async {
    if (!_settings.isEnabled) {
      state = state.copyWith(
        errorMessage: 'AI Insights is disabled. Enable it in Settings.',
      );
      return;
    }

    if (!PromptRepository.isTaskRelated(text)) {
      final offTopicMsg = AIMessage(
        id: _uuid.v4(),
        role: AIRole.assistant,
        content: PromptRepository.offTopicResponse,
        timestamp: DateTime.now(),
      );
      state = state.copyWith(
        messages: [...state.messages, offTopicMsg],
      );
      return;
    }

    final userMsg = AIMessage(
      id: _uuid.v4(),
      role: AIRole.user,
      content: text,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isLoading: true,
      errorMessage: null,
    );

    try {
      final provider = AIProviderFactory.create(_settings);
      final contextJson =
          TaskContextBuilder.build(tasks, projects, text, DateTime.now());
      final systemPrompt = PromptRepository.systemPrompt(contextJson);

      final rawResponse = await provider.query(
        systemPrompt: systemPrompt,
        userMessage: text,
        conversationHistory: state.messages.take(10).toList(),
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
        unawaited(_persistConversation(updatedMessages));
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(e.toString()),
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

    if (state.conversationId == null) {
      final id = _uuid.v4();
      final conversation = AIConversation(
        id: id,
        title: title,
        messages: messages,
        createdAt: now,
        updatedAt: now,
      );
      await _conversationRepo.save(conversation);
      state = state.copyWith(conversationId: id);
    } else {
      final existing = await _conversationRepo.load(state.conversationId!);
      if (existing != null) {
        await _conversationRepo
            .update(existing.copyWith(messages: messages, updatedAt: now));
      }
    }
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
      return 'Invalid API key. Check Settings → AI Insights.';
    }
    if (raw.contains('Rate limit')) {
      return 'Rate limit reached. Please wait a moment.';
    }
    if (raw.contains('unavailable') || raw.contains('500')) {
      return 'AI service unavailable. Please try again.';
    }
    if (raw.contains('TimeoutException') || raw.contains('timed out')) {
      return 'Request timed out. Please try again.';
    }
    if (raw.contains('No response')) {
      return 'No response received. Please try again.';
    }
    return 'Something went wrong. Please try again.';
  }
}
