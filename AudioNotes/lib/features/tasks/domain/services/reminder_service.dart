abstract class ReminderService {
  Future<void> initialize();
  Future<void> requestPermission();
  Future<void> schedule(String taskId, String taskTitle, DateTime at);
  Future<void> cancel(String taskId);
}
