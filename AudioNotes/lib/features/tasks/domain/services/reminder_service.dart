abstract class ReminderService {
  Future<void> initialize();
  Future<void> requestPermission();
  Future<void> schedule(String taskId, String taskTitle, DateTime at);
  Future<void> cancel(String taskId);
  Future<void> scheduleRecurringOccurrences(
      String taskId, String taskTitle, List<DateTime> times);
  Future<void> cancelRecurring(String taskId);
}
