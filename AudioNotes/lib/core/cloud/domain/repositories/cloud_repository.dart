abstract class CloudRepository {
  Future<bool> isAvailable();

  // Future capabilities (not yet implemented):
  // Future<void> syncTasks();
  // Future<void> backupToCloud();
  // Future<void> shareProject(String projectId);
  // Future<void> fetchRemoteTasks();
}
