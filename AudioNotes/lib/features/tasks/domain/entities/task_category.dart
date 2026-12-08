import '../../../../core/l10n/l10n.dart';

enum TaskCategory {
  shopping,
  work,
  personal,
  health,
  finance,
  home,
  family,
  travel,
  education,
  other;

  String get label => switch (this) {
        shopping => tr('Shopping'),
        work => tr('Work'),
        personal => tr('Personal'),
        health => tr('Health'),
        finance => tr('Finance'),
        home => tr('Home'),
        family => tr('Family'),
        travel => tr('Travel'),
        education => tr('Education'),
        other => tr('Other'),
      };

  static TaskCategory fromString(String? s) {
    if (s == null) return TaskCategory.other;
    try {
      return TaskCategory.values.firstWhere((c) => c.name == s.toLowerCase());
    } catch (_) {
      return TaskCategory.other;
    }
  }
}
