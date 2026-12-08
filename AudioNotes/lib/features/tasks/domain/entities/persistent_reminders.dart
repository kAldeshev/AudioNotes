import 'package:equatable/equatable.dart';

import 'priority.dart';
import 'task.dart';

/// Reminders that repeat until a high-priority task is done. The user picks
/// any interval and how many times to repeat.
class PersistentReminders extends Equatable {
  const PersistentReminders({
    this.enabled = true,
    this.interval = const Duration(minutes: 10),
    this.repeats = 6,
  });

  static const minInterval = Duration(minutes: 1);
  static const maxInterval = Duration(hours: 24);
  static const maxRepeats = 50;

  final bool enabled;
  final Duration interval;

  /// Reminders after the first one.
  final int repeats;

  /// Values out of range are brought into it.
  PersistentReminders normalized() => PersistentReminders(
        enabled: enabled,
        interval: Duration(
          minutes: interval.inMinutes
              .clamp(minInterval.inMinutes, maxInterval.inMinutes),
        ),
        repeats: repeats.clamp(1, maxRepeats),
      );

  bool appliesTo(Task task) =>
      enabled &&
      task.priority == TaskPriority.high &&
      !task.isCompleted &&
      !task.isRecurring &&
      task.reminderAt != null;

  /// The repeats after a reminder at [at] that are still ahead of [now].
  List<DateTime> followUps(DateTime at, DateTime now) => [
        for (var k = 1; k <= repeats; k++)
          if (at.add(interval * k).isAfter(now)) at.add(interval * k),
      ];

  /// Whether repeats of a reminder at [at] may still be waiting.
  bool pendingAfter(DateTime at, DateTime now) =>
      at.add(interval * repeats).isAfter(now);

  PersistentReminders copyWith({
    bool? enabled,
    Duration? interval,
    int? repeats,
  }) =>
      PersistentReminders(
        enabled: enabled ?? this.enabled,
        interval: interval ?? this.interval,
        repeats: repeats ?? this.repeats,
      );

  @override
  List<Object?> get props => [enabled, interval, repeats];
}
