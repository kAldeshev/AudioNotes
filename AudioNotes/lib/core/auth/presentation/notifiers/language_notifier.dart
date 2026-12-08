import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';

enum AppLanguage {
  system,
  english,
  russian;

  String get displayName => switch (this) {
        AppLanguage.system => tr('Same as phone'),
        // Each language in its own name, so it can be found in any language.
        AppLanguage.english => 'English',
        AppLanguage.russian => 'Русский',
      };

  /// The interface language; "System" follows the phone.
  AppLocale resolve(String deviceLanguageCode) => switch (this) {
        AppLanguage.system => AppLocale.fromCode(deviceLanguageCode),
        AppLanguage.english => AppLocale.en,
        AppLanguage.russian => AppLocale.ru,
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
