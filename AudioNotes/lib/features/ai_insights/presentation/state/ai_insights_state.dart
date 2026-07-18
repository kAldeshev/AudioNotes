import 'package:equatable/equatable.dart';

import '../../domain/entities/ai_message.dart';

class AIInsightsState extends Equatable {
  const AIInsightsState({
    this.messages = const [],
    this.isLoading = false,
    this.errorMessage,
    this.conversationId,
  });

  final List<AIMessage> messages;
  final bool isLoading;
  final String? errorMessage;
  final String? conversationId;

  bool get isEmpty => messages.isEmpty;

  static const _keep = Object();

  AIInsightsState copyWith({
    List<AIMessage>? messages,
    bool? isLoading,
    Object? errorMessage = _keep,
    Object? conversationId = _keep,
  }) =>
      AIInsightsState(
        messages: messages ?? this.messages,
        isLoading: isLoading ?? this.isLoading,
        errorMessage:
            errorMessage == _keep ? this.errorMessage : errorMessage as String?,
        conversationId: conversationId == _keep
            ? this.conversationId
            : conversationId as String?,
      );

  @override
  List<Object?> get props =>
      [messages, isLoading, errorMessage, conversationId];
}
