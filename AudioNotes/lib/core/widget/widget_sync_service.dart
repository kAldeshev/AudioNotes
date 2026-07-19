import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Updates the Android home screen widget with the current today-task count.
///
/// Skipped silently when the user has disabled widget sync in Settings,
/// or when HomeWidget operations fail (widget not placed on home screen).
class WidgetSyncService {
  const WidgetSyncService(this._prefs);

  final SharedPreferences _prefs;

  bool get _isEnabled =>
      _prefs.getBool(AppConstants.widgetSyncEnabledKey) ?? true;

  Future<void> updateTodayCount(int count) async {
    if (!_isEnabled) return;
    try {
      await HomeWidget.saveWidgetData<int>(
          AppConstants.widgetTodayCountKey, count);
      await HomeWidget.updateWidget(
        androidName: AppConstants.widgetAndroidName,
      );
      // Also update the small widget (shares the same receiver update call)
      await HomeWidget.updateWidget(
        androidName: 'AudioNotesSmallWidget',
      );
    } catch (_) {
      // Widget not placed or platform error — ignore
    }
  }
}
