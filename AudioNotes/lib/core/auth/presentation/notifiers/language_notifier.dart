import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';

enum AppLanguage {
  system,
  english,
  russian;

  String get displayName => switch (this) {
        AppLanguage.system  => 'System',
        AppLanguage.english => 'English',
        AppLanguage.russian => 'Russian',
      };
}

class LanguageNotifier extends StateNotifier<AppLanguage> {
  final SharedPreferences _prefs;

  LanguageNotifier(this._prefs) : super(_load(_prefs));

  void setLanguage(AppLanguage lang) {
    _prefs.setString(AppConstants.languageKey, lang.name);
    state = lang;
  }

  static AppLanguage _load(SharedPreferences prefs) {
    final name = prefs.getString(AppConstants.languageKey);
    if (name == null) return AppLanguage.system;
    try {
      return AppLanguage.values.firstWhere((l) => l.name == name);
    } catch (_) {
      return AppLanguage.system;
    }
  }
}
