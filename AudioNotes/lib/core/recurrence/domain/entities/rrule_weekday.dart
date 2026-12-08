import '../../../l10n/l10n.dart';

enum RRuleWeekday {
  monday('MO'),
  tuesday('TU'),
  wednesday('WE'),
  thursday('TH'),
  friday('FR'),
  saturday('SA'),
  sunday('SU');

  const RRuleWeekday(this.rruleCode);

  final String rruleCode;

  String get shortLabel => switch (this) {
        monday => tr('Mo'),
        tuesday => tr('Tu'),
        wednesday => tr('We'),
        thursday => tr('Th'),
        friday => tr('Fr'),
        saturday => tr('Sa'),
        sunday => tr('Su'),
      };

  String get fullLabel => switch (this) {
        monday => tr('Monday'),
        tuesday => tr('Tuesday'),
        wednesday => tr('Wednesday'),
        thursday => tr('Thursday'),
        friday => tr('Friday'),
        saturday => tr('Saturday'),
        sunday => tr('Sunday'),
      };

  static RRuleWeekday? fromCode(String code) {
    final upper = code.toUpperCase();
    for (final day in values) {
      if (day.rruleCode == upper) return day;
    }
    return null;
  }

  static RRuleWeekday fromDartWeekday(int weekday) {
    // DateTime.weekday: 1=Monday … 7=Sunday
    return values[weekday - 1];
  }
}
