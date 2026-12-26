import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../domain/services/reminder_service.dart';

class ReminderServiceImpl implements ReminderService {
  static const _channelId = 'task_reminders';
  static const _channelName = 'Task Reminders';
  static const _recurringSlots = 10;
  static const _doneAction = 'done';

  /// Ids of repeats sit above every other reminder id.
  static const _followUpBase = 1000000;
  static const _followUpSlots = 64;

  final _done = <String>[];
  final _doneController = StreamController<void>.broadcast();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<void> initialize() async {
    const androidSettings =
        AndroidInitializationSettings('@drawable/ic_notification');
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onResponse,
    );
    // "Done" opens the app; after a cold start the tap arrives here.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if ((launch?.didNotificationLaunchApp ?? false) && response != null) {
      _onResponse(response);
    }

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
      _details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: taskId,
    );
  }

  @override
  Future<void> cancel(String taskId) async {
    await _plugin.cancel(_notifId(taskId));
    await cancelFollowUps(taskId);
  }

  void _onResponse(NotificationResponse response) {
    final taskId = response.payload;
    if (response.actionId != _doneAction || taskId == null || taskId.isEmpty) {
      return;
    }
    _done.add(taskId);
    _doneController.add(null);
  }

  @override
  Stream<void> get doneTapped => _doneController.stream;

  @override
  List<String> takeDone() {
    final ids = List.of(_done);
    _done.clear();
    return ids;
  }

  @override
  Future<void> scheduleFollowUps(
    String taskId,
    String taskTitle,
    List<DateTime> times,
  ) async {
    await cancelFollowUps(taskId);
    final count = times.length < _followUpSlots ? times.length : _followUpSlots;
    for (var k = 0; k < count; k++) {
      await _plugin.zonedSchedule(
        _followUpId(taskId, k),
        taskTitle,
        'Reminder ${k + 2} of ${count + 1}: still not done',
        tz.TZDateTime.from(times[k], tz.local),
        _details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: taskId,
      );
    }
  }

  @override
  Future<void> cancelFollowUps(String taskId) async {
    for (var k = 0; k < _followUpSlots; k++) {
      await _plugin.cancel(_followUpId(taskId, k));
    }
  }

  /// A reminder with a "Done" button.
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@drawable/ic_notification',
      actions: [
        AndroidNotificationAction(
          _doneAction,
          'Done',
          showsUserInterface: true,
        ),
      ],
    ),
  );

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
              icon: '@drawable/ic_notification',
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
  int _followUpId(String taskId, int slot) =>
      _followUpBase + (taskId.hashCode.abs() % 100000) * _followUpSlots + slot;
  int _occurrenceNotifId(String taskId, int slot) =>
      (taskId.hashCode.abs() + slot) % 1000000;
}
