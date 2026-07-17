import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../domain/services/reminder_service.dart';

class ReminderServiceImpl implements ReminderService {
  static const _channelId = 'task_reminders';
  static const _channelName = 'Task Reminders';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<void> initialize() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings);

    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Scheduled task reminders',
        importance: Importance.high,
      ),
    );
  }

  @override
  Future<void> requestPermission() async {
    // POST_NOTIFICATIONS — Android 13+
    await _android?.requestNotificationsPermission();

    // SCHEDULE_EXACT_ALARM — Android 12+; opens system "Alarms & Reminders" page
    final canExact = await _android?.canScheduleExactNotifications() ?? true;
    if (!canExact) {
      await _android?.requestExactAlarmsPermission();
    }
  }

  @override
  Future<void> schedule(String taskId, String taskTitle, DateTime at) async {
    if (at.isBefore(DateTime.now())) return;

    // Verify exact alarm permission before attempting to schedule
    final canExact = await _android?.canScheduleExactNotifications() ?? true;
    if (!canExact) {
      throw Exception(
        'Alarms & Reminders permission not granted. '
        'Go to Settings → Apps → AudioNotes → Alarms & Reminders and enable it.',
      );
    }

    await _plugin.zonedSchedule(
      _notifId(taskId),
      taskTitle,
      '',
      tz.TZDateTime.from(at, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: taskId,
    );
  }

  @override
  Future<void> cancel(String taskId) async {
    await _plugin.cancel(_notifId(taskId));
  }

  int _notifId(String taskId) => taskId.hashCode.abs() % 1000000;
}
