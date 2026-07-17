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
        monday => 'Mo',
        tuesday => 'Tu',
        wednesday => 'We',
        thursday => 'Th',
        friday => 'Fr',
        saturday => 'Sa',
        sunday => 'Su',
      };

  String get fullLabel => switch (this) {
        monday => 'Monday',
        tuesday => 'Tuesday',
        wednesday => 'Wednesday',
        thursday => 'Thursday',
        friday => 'Friday',
        saturday => 'Saturday',
        sunday => 'Sunday',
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
