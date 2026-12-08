abstract class ReminderService {
  Future<void> initialize();
  Future<void> requestPermission();
  Future<void> schedule(String taskId, String taskTitle, DateTime at);

  /// Cancels the reminder of a task and any repeats of it.
  Future<void> cancel(String taskId);
  Future<void> scheduleRecurringOccurrences(
      String taskId, String taskTitle, List<DateTime> times);
  Future<void> cancelRecurring(String taskId);

  /// Repeats of a reminder at [times], replacing earlier ones.
  Future<void> scheduleFollowUps(
      String taskId, String taskTitle, List<DateTime> times);
  Future<void> cancelFollowUps(String taskId);

  /// Fires when "Done" is tapped on a reminder.
  Stream<void> get doneTapped;

  /// Ids of tasks marked done from a reminder and not taken yet.
  List<String> takeDone();
}
