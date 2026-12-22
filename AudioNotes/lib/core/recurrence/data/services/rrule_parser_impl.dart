import '../../domain/entities/recurrence_frequency.dart';
import '../../domain/entities/recurrence_rule.dart';
import '../../domain/entities/rrule_weekday.dart';
import '../../domain/services/rrule_parser.dart';

class RRuleParserImpl implements RRuleParser {
  const RRuleParserImpl();

  @override
  RecurrenceRule? parse(String? rrule) {
    if (rrule == null || rrule.trim().isEmpty) return null;

    try {
      return _doParse(rrule.trim());
    } catch (_) {
      return null;
    }
  }

  RecurrenceRule? _doParse(String rrule) {
    RecurrenceFrequency? frequency;
    int interval = 1;
    final byWeekDays = <RRuleWeekday>[];
    int? byMonthDay;
    int? bySetPos;
    int? byMonth;
    DateTime? until;
    int? count;
    DateTime? startDate;
    int? atHour;
    int? atMinute;

    for (final part in rrule.split(';')) {
      final eqIdx = part.indexOf('=');
      if (eqIdx < 0) continue;
      final key = part.substring(0, eqIdx).toUpperCase();
      final value = part.substring(eqIdx + 1);

      switch (key) {
        case 'FREQ':
          for (final f in RecurrenceFrequency.values) {
            if (f.rruleValue == value.toUpperCase()) {
              frequency = f;
              break;
            }
          }

        case 'INTERVAL':
          // Zero or less would repeat the same day forever.
          final parsed = int.tryParse(value) ?? 1;
          interval = parsed < 1 ? 1 : parsed;

        case 'BYDAY':
          for (final token in value.split(',')) {
            final parsed = _parseByDayToken(token.trim());
            if (parsed != null) {
              final (pos, day) = parsed;
              if (pos != null) {
                bySetPos = pos;
              }
              if (day != null) byWeekDays.add(day);
            }
          }

        case 'BYMONTHDAY':
          byMonthDay = int.tryParse(value);

        case 'BYMONTH':
          byMonth = int.tryParse(value);

        case 'UNTIL':
          until = _parseUntil(value);

        case 'COUNT':
          count = int.tryParse(value);

        case 'X-START':
          startDate = DateTime.tryParse(value);

        case 'BYHOUR':
          atHour = int.tryParse(value);

        case 'BYMINUTE':
          atMinute = int.tryParse(value);
      }
    }

    if (frequency == null) return null;

    return RecurrenceRule(
      frequency: frequency,
      interval: interval,
      byWeekDays: byWeekDays,
      byMonthDay: byMonthDay,
      bySetPos: bySetPos,
      byMonth: byMonth,
      until: until,
      count: count,
      startDate: startDate,
      atHour: atHour,
      atMinute: atMinute,
    );
  }

  /// Parses a BYDAY token like "1MO", "-1FR", "MO".
  /// Returns (position?, weekday?) tuple.
  (int?, RRuleWeekday?)? _parseByDayToken(String token) {
    if (token.isEmpty) return null;

    // Try to extract leading integer prefix (e.g. "1", "-1", "2")
    final match =
        RegExp(r'^(-?\d+)([A-Z]{2})$').firstMatch(token.toUpperCase());
    if (match != null) {
      final pos = int.tryParse(match.group(1)!);
      final day = RRuleWeekday.fromCode(match.group(2)!);
      return (pos, day);
    }

    // No position prefix — plain weekday code
    final day = RRuleWeekday.fromCode(token.toUpperCase());
    if (day != null) return (null, day);

    return null;
  }

  DateTime? _parseUntil(String value) {
    try {
      // Formats: 20261231T000000Z or 20261231T000000 or 20261231
      var s = value.toUpperCase().replaceAll('Z', '');
      if (s.length == 8) s = '${s}T000000';
      final year = int.parse(s.substring(0, 4));
      final month = int.parse(s.substring(4, 6));
      final day = int.parse(s.substring(6, 8));
      final hour = s.length >= 13 ? int.parse(s.substring(9, 11)) : 0;
      final minute = s.length >= 15 ? int.parse(s.substring(11, 13)) : 0;
      final second = s.length >= 17 ? int.parse(s.substring(13, 15)) : 0;
      return DateTime.utc(year, month, day, hour, minute, second).toLocal();
    } catch (_) {
      return null;
    }
  }
}
