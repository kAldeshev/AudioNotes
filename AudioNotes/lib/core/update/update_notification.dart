import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// The system notification of an update download. While the download runs
/// it belongs to a foreground service, so Android keeps the app alive when
/// it is minimised. Every call is best-effort: without notifications the
/// download still works while the app stays open.
class UpdateNotification {
  const UpdateNotification();

  static const _id = 0x7FFF0A01;
  static const _channelId = 'app_updates';
  static const _channelName = 'App updates';

  static final _plugin = FlutterLocalNotificationsPlugin();

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static AndroidNotificationDetails _details({
    int? percent,
    bool ongoing = true,
  }) =>
      AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.low,
        priority: Priority.low,
        icon: '@drawable/ic_notification',
        ongoing: ongoing,
        autoCancel: !ongoing,
        onlyAlertOnce: true,
        showProgress: ongoing,
        maxProgress: 100,
        progress: percent ?? 0,
        indeterminate: ongoing && percent == null,
      );

  /// Starts the foreground service with an indeterminate progress bar.
  Future<void> start(String title) => _guard(() async {
        await _android?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: 'Progress of app update downloads',
            importance: Importance.low,
          ),
        );
        await _android?.startForegroundService(
          _id,
          title,
          null,
          notificationDetails: _details(),
          startType: AndroidServiceStartType.startNotSticky,
          foregroundServiceTypes: {
            AndroidServiceForegroundType.foregroundServiceTypeDataSync,
          },
        );
      });

  Future<void> progress(String title, int? percent) => _guard(
        () => _plugin.show(
          _id,
          title,
          percent == null ? null : '$percent%',
          NotificationDetails(android: _details(percent: percent)),
        ),
      );

  /// Ends the service and leaves a notification that opens the app.
  Future<void> ready(String title, String body) => _guard(() async {
        await _android?.stopForegroundService();
        await _plugin.show(
          _id,
          title,
          body,
          NotificationDetails(android: _details(ongoing: false)),
        );
      });

  /// Ends the service and removes the notification.
  Future<void> clear() => _guard(() async {
        await _android?.stopForegroundService();
        await _plugin.cancel(_id);
      });

  static Future<void> _guard(Future<void> Function() action) async {
    if (!Platform.isAndroid) return;
    try {
      await action();
    } catch (_) {
      // Notifications are optional; the download itself goes on.
    }
  }
}
