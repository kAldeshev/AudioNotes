import '../entities/recurrence_rule.dart';

abstract class RRuleParser {
  /// Parses an RRULE string into a [RecurrenceRule].
  /// Returns null when the string is empty, null, or unsupported.
  /// Never throws — silently returns best-effort or null.
  RecurrenceRule? parse(String? rrule);
}
