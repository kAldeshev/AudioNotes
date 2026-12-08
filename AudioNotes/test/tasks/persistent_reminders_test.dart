import 'package:audio_notes/core/constants/app_constants.dart';
import 'package:audio_notes/features/tasks/domain/entities/persistent_reminders.dart';
import 'package:audio_notes/features/tasks/domain/entities/priority.dart';
import 'package:audio_notes/features/tasks/domain/entities/task.dart';
import 'package:audio_notes/features/tasks/presentation/state/persistent_reminders_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final at = DateTime(2026, 12, 8, 10);
  const settings = PersistentReminders(
    interval: Duration(minutes: 7),
    repeats: 3,
  );

  Task task({
    TaskPriority priority = TaskPriority.high,
    bool done = false,
    bool recurring = false,
    DateTime? reminderAt,
  }) =>
      Task(
        id: 't',
        title: 't',
        isCompleted: done,
        createdAt: at,
        priority: priority,
        isRecurring: recurring,
        reminderAt: reminderAt ?? at,
      );

  group('PersistentReminders', () {
    test('repeats at any interval the user set', () {
      expect(settings.followUps(at, at), [
        at.add(const Duration(minutes: 7)),
        at.add(const Duration(minutes: 14)),
        at.add(const Duration(minutes: 21)),
      ]);
    });

    test('skips repeats already in the past', () {
      expect(
        settings.followUps(at, at.add(const Duration(minutes: 15))),
        [at.add(const Duration(minutes: 21))],
      );
      expect(settings.followUps(at, at.add(const Duration(hours: 1))), isEmpty);
    });

    test('only for open, one-off, high-priority tasks with a reminder', () {
      expect(settings.appliesTo(task()), isTrue);
      expect(settings.appliesTo(task(priority: TaskPriority.medium)), isFalse);
      expect(settings.appliesTo(task(done: true)), isFalse);
      expect(settings.appliesTo(task(recurring: true)), isFalse);
      expect(
        settings.appliesTo(
          Task(id: 'x', title: 'x', isCompleted: false, createdAt: at),
        ),
        isFalse,
      );
      expect(settings.copyWith(enabled: false).appliesTo(task()), isFalse);
    });

    test('pending until the last repeat', () {
      expect(
        settings.pendingAfter(at, at.add(const Duration(minutes: 20))),
        isTrue,
      );
      expect(
        settings.pendingAfter(at, at.add(const Duration(minutes: 21))),
        isFalse,
      );
    });

    test('brings values into range', () {
      const wild = PersistentReminders(interval: Duration.zero, repeats: 500);
      expect(wild.normalized().interval, const Duration(minutes: 1));
      expect(wild.normalized().repeats, PersistentReminders.maxRepeats);
      expect(
        const PersistentReminders(interval: Duration(days: 3), repeats: 0)
            .normalized(),
        const PersistentReminders(interval: Duration(hours: 24), repeats: 1),
      );
    });
  });

  group('PersistentRemindersStore', () {
    test('defaults: on, every 10 minutes, 6 times', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(PersistentRemindersStore.read(prefs), const PersistentReminders());
    });

    test('saves and reads the user values', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const value = PersistentReminders(
        enabled: false,
        interval: Duration(minutes: 95),
        repeats: 12,
      );
      await PersistentRemindersStore.write(prefs, value);
      expect(prefs.getInt(AppConstants.persistentRemindersIntervalKey), 95);
      expect(PersistentRemindersStore.read(prefs), value);
    });
  });
}
