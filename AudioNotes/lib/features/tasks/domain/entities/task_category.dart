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
        shopping => 'Shopping',
        work => 'Work',
        personal => 'Personal',
        health => 'Health',
        finance => 'Finance',
        home => 'Home',
        family => 'Family',
        travel => 'Travel',
        education => 'Education',
        other => 'Other',
      };

  static TaskCategory fromString(String? s) {
    if (s == null) return TaskCategory.other;
    try {
      return TaskCategory.values
          .firstWhere((c) => c.name == s.toLowerCase());
    } catch (_) {
      return TaskCategory.other;
    }
  }
}
