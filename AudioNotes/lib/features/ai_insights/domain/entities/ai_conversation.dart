import 'package:equatable/equatable.dart';

import 'ai_message.dart';

class AIConversation extends Equatable {
  const AIConversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final List<AIMessage> messages;
  final DateTime createdAt;
  final DateTime updatedAt;

  AIConversation copyWith({
    String? id,
    String? title,
    List<AIMessage>? messages,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      AIConversation(
        id: id ?? this.id,
        title: title ?? this.title,
        messages: messages ?? this.messages,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  List<Object?> get props => [id, title, messages, createdAt, updatedAt];
}
