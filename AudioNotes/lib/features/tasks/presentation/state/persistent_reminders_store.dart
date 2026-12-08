import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/persistent_reminders.dart';

/// Keeps the repeat settings of reminders in preferences.
abstract final class PersistentRemindersStore {
  static PersistentReminders read(SharedPreferences prefs) {
    const defaults = PersistentReminders();
    return PersistentReminders(
      enabled: prefs.getBool(AppConstants.persistentRemindersEnabledKey) ??
          defaults.enabled,
      interval: Duration(
        minutes: prefs.getInt(AppConstants.persistentRemindersIntervalKey) ??
            defaults.interval.inMinutes,
      ),
      repeats: prefs.getInt(AppConstants.persistentRemindersRepeatsKey) ??
          defaults.repeats,
    ).normalized();
  }

  static Future<void> write(
    SharedPreferences prefs,
    PersistentReminders value,
  ) async {
    await prefs.setBool(
      AppConstants.persistentRemindersEnabledKey,
      value.enabled,
    );
    await prefs.setInt(
      AppConstants.persistentRemindersIntervalKey,
      value.interval.inMinutes,
    );
    await prefs.setInt(
      AppConstants.persistentRemindersRepeatsKey,
      value.repeats,
    );
  }
}
