import '../entities/recurrence_rule.dart';

abstract class RRuleGenerator {
  /// Produces the RRULE string, e.g. "FREQ=WEEKLY;BYDAY=MO,WE,FR".
  String generate(RecurrenceRule rule);

  /// Human-readable summary, e.g. "Every Monday", "Every 2 weeks".
  String humanReadable(RecurrenceRule rule);
}
