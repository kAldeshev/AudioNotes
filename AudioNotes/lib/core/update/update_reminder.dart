/// When to offer an update again after the banner was swiped away.
abstract final class UpdateReminder {
  static const interval = Duration(days: 7);

  /// A dismissed version comes back a week later; a newer one shows at once.
  static bool shouldShow({
    required int versionCode,
    required DateTime now,
    int? dismissedVersion,
    DateTime? dismissedAt,
  }) {
    if (dismissedVersion == null || dismissedAt == null) return true;
    if (versionCode > dismissedVersion) return true;
    return !now.isBefore(dismissedAt.add(interval));
  }
}
