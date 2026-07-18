import 'package:flutter/material.dart';

import '../../domain/entities/ai_message.dart';

class AIMessageBubble extends StatelessWidget {
  const AIMessageBubble({super.key, required this.message});

  final AIMessage message;

  bool get _isUser => message.role == AIRole.user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = _isUser
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surfaceContainerHighest;
    final textColor = _isUser
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.onSurfaceVariant;

    return Align(
      alignment: _isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(_isUser ? 18 : 4),
              bottomRight: Radius.circular(_isUser ? 4 : 18),
            ),
          ),
          child: Text(
            message.content,
            style: theme.textTheme.bodyMedium?.copyWith(color: textColor),
          ),
        ),
      ),
    );
  }
}
