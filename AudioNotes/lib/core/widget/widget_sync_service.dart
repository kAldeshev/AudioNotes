import 'package:home_widget/home_widget.dart';

import '../constants/app_constants.dart';

/// Updates the Android home screen widget with the current today-task count.
/// Always on; failures (no widget placed) are ignored.
class WidgetSyncService {
  const WidgetSyncService();

  Future<void> updateTodayCount(int count) async {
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
