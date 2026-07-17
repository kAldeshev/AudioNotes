import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../domain/services/reminder_service.dart';

class ReminderServiceImpl implements ReminderService {
  static const _channelId = 'task_reminders';
  static const _channelName = 'Task Reminders';
  static const _recurringSlots = 10;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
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
    await _android?.requestNotificationsPermission();
    final canExact = await _android?.canScheduleExactNotifications() ?? true;
    if (!canExact) {
      await _android?.requestExactAlarmsPermission();
    }
  }

  @override
  Future<void> schedule(String taskId, String taskTitle, DateTime at) async {
    if (at.isBefore(DateTime.now())) return;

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

  @override
  Future<void> cancelRecurring(String taskId) async {
    for (var slot = 0; slot < _recurringSlots; slot++) {
      await _plugin.cancel(_occurrenceNotifId(taskId, slot));
    }
  }

  @override
  Future<void> scheduleRecurringOccurrences(
      String taskId, String taskTitle, List<DateTime> times) async {
    await cancelRecurring(taskId);
    final now = DateTime.now();
    final futureTimes = times.where((t) => t.isAfter(now)).toList();
    final count = futureTimes.length < _recurringSlots
        ? futureTimes.length
        : _recurringSlots;
    for (var slot = 0; slot < count; slot++) {
      try {
        await _plugin.zonedSchedule(
          _occurrenceNotifId(taskId, slot),
          taskTitle,
          '',
          tz.TZDateTime.from(futureTimes[slot], tz.local),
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
          payload: '$taskId:$slot',
        );
      } catch (_) {
        // Skip slots that fail (e.g. exact alarm permission not granted)
      }
    }
  }

  int _notifId(String taskId) => taskId.hashCode.abs() % 1000000;
  int _occurrenceNotifId(String taskId, int slot) =>
      (taskId.hashCode.abs() + slot) % 1000000;
}
