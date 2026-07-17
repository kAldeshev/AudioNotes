import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/recurrence_providers.dart';

class RecurrenceSummary extends ConsumerWidget {
  const RecurrenceSummary({super.key, required this.rrule});

  final String rrule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parser = ref.watch(rruleParserProvider);
    final generator = ref.watch(rruleGeneratorProvider);
    final rule = parser.parse(rrule);
    if (rule == null) return const SizedBox.shrink();

    final label = generator.humanReadable(rule);
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.repeat_rounded,
          size: 14,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Text(label, style: muted),
      ],
    );
  }
}
