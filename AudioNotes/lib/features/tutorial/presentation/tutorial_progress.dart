import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../tasks/presentation/providers/providers.dart';

/// How far the user got in the guided tour. The main screen tour comes in
/// parts, so a new user is not shown everything at once.
class TutorialProgress {
  TutorialProgress(this._prefs);

  static const _stageKey = 'tutorial_stage';
  static const _settingsKey = 'tutorial_settings_done';

  /// Parts of the main screen tour; a [stage] this high means it is over.
  static const mainStages = 3;

  final SharedPreferences _prefs;

  /// Set when the user asks to see the tour again; it then runs in one go.
  bool replay = false;

  int get stage => _prefs.getInt(_stageKey) ?? 0;

  Future<void> setStage(int value) => _prefs.setInt(_stageKey, value);

  bool get settingsDone => _prefs.getBool(_settingsKey) ?? false;

  Future<void> finishSettings() => _prefs.setBool(_settingsKey, true);

  Future<void> restart() async {
    replay = true;
    await setStage(0);
    await _prefs.setBool(_settingsKey, false);
  }

  Future<void> skipAll() async {
    replay = false;
    await setStage(mainStages);
    await finishSettings();
  }
}

final tutorialProgressProvider = Provider<TutorialProgress>(
  (ref) => TutorialProgress(ref.watch(sharedPreferencesProvider)),
);
