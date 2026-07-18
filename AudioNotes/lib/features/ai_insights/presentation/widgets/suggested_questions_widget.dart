import 'package:flutter/material.dart';

import '../../data/services/prompt_repository.dart';

class SuggestedQuestionsWidget extends StatelessWidget {
  const SuggestedQuestionsWidget({super.key, required this.onSelected});

  final void Function(String question) onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ask about your tasks',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: PromptRepository.suggestedQuestions
                .map(
                  (q) => ActionChip(
                    label: Text(q),
                    onPressed: () => onSelected(q),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}
