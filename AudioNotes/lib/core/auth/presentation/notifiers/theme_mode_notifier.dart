import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final SharedPreferences _prefs;

  ThemeModeNotifier(this._prefs) : super(_load(_prefs));

  void setTheme(ThemeMode mode) {
    _prefs.setString(AppConstants.themeModeKey, mode.name);
    state = mode;
  }

  static ThemeMode _load(SharedPreferences prefs) {
    final name = prefs.getString(AppConstants.themeModeKey);
    if (name == null) return ThemeMode.system;
    try {
      return ThemeMode.values.firstWhere((m) => m.name == name);
    } catch (_) {
      return ThemeMode.system;
    }
  }
}
