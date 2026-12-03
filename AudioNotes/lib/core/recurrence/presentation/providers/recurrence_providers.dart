import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/occurrence_generator_impl.dart';
import '../../data/services/rrule_generator_impl.dart';
import '../../data/services/rrule_parser_impl.dart';
import '../../domain/services/occurrence_generator.dart';
import '../../domain/services/recurring_task_planner.dart';
import '../../domain/services/rrule_generator.dart';
import '../../domain/services/rrule_parser.dart';

final rruleGeneratorProvider = Provider<RRuleGenerator>(
  (_) => const RRuleGeneratorImpl(),
);

final recurringTaskPlannerProvider = Provider<RecurringTaskPlanner>((ref) {
  return RecurringTaskPlanner(
    ref.watch(rruleParserProvider),
    ref.watch(rruleGeneratorProvider),
    ref.watch(occurrenceGeneratorProvider),
  );
});

final rruleParserProvider = Provider<RRuleParser>(
  (_) => const RRuleParserImpl(),
);

final occurrenceGeneratorProvider = Provider<OccurrenceGenerator>(
  (ref) => OccurrenceGeneratorImpl(ref.watch(rruleParserProvider)),
);
