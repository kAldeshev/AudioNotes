enum RecurrenceFrequency {
  daily,
  weekly,
  monthly,
  yearly;

  String get rruleValue => name.toUpperCase();

  String get label => switch (this) {
        daily => 'Daily',
        weekly => 'Weekly',
        monthly => 'Monthly',
        yearly => 'Yearly',
      };
}
