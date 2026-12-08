import '../../../../core/l10n/l10n.dart';

enum RecurrenceFrequency {
  daily,
  weekly,
  monthly,
  yearly;

  String get rruleValue => name.toUpperCase();

  String get label => switch (this) {
        daily => tr('Daily'),
        weekly => tr('Weekly'),
        monthly => tr('Monthly'),
        yearly => tr('Yearly'),
      };
}
