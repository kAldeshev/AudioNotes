import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/persistent_reminders.dart';
import '../state/persistent_reminders_store.dart';

class PersistentRemindersNotifier extends StateNotifier<PersistentReminders> {
  PersistentRemindersNotifier(this._prefs, {required this.onChanged})
      : super(PersistentRemindersStore.read(_prefs));

  final SharedPreferences _prefs;

  /// Gets the settings before the change, to move scheduled repeats.
  final Future<void> Function(PersistentReminders old) onChanged;

  Future<void> update(PersistentReminders value) async {
    final old = state;
    final next = value.normalized();
    if (next == old) return;
    await PersistentRemindersStore.write(_prefs, next);
    state = next;
    await onChanged(old);
  }
}
