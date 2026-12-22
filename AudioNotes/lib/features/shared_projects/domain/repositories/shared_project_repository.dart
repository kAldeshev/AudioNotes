import '../../../../core/auth/domain/entities/app_user.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';
import '../entities/project_invitation.dart';
import '../entities/shared_task_changes.dart';

abstract class SharedProjectRepository {
  // ── User registration / lookup ──────────────────────────────────────────

  /// Registers or updates the current user document in Firestore.
  Future<void> registerUser(AppUser user, String firebaseUid);

  /// Whether someone with this email uses the app.
  Future<bool> isRegistered(String email);

  // ── Invitations ──────────────────────────────────────────────────────────

  Future<void> sendInvitation(ProjectInvitation invitation);

  /// Stream of pending invitations addressed to [userEmail].
  Stream<List<ProjectInvitation>> watchInvitations(String userEmail);

  /// Marks the invitation accepted and adds [user] to the shared project's
  /// member list in Firestore.
  Future<void> acceptInvitation(
    String invitationId,
    AppUser user,
    String firebaseUid,
  );

  Future<void> declineInvitation(String invitationId);

  // ── Shared project lifecycle ─────────────────────────────────────────────

  /// Creates the shared project in Firestore, or updates its name and color
  /// when it is already there.
  Future<void> publishProject(
    Project project,
    AppUser owner,
    String firebaseUid,
  );

  /// Updates project name/color in Firestore.
  Future<void> updateProjectMetadata(Project project);

  /// Removes a member from the shared project.
  Future<void> removeMember(String projectId, String memberFirebaseUid);

  /// Deletes the shared project with its tasks and invitations (owner only).
  Future<void> stopSharing(String projectId, String ownerUid);

  // ── Task sync ────────────────────────────────────────────────────────────

  /// Creates or updates a task in the shared project's tasks subcollection.
  Future<void> syncTask(Task task, String projectId, String updatedByUid);

  /// Uploads tasks a project had before it was shared.
  Future<void> uploadTasks(
    List<Task> tasks,
    String projectId,
    String updatedByUid,
  );

  /// Deletes a task from the shared project's tasks subcollection.
  Future<void> deleteTask(String taskId, String projectId);

  /// Real-time changes of the tasks in a shared project.
  Stream<SharedTaskChanges> watchTasks(String projectId);

  /// The project as it changes; null once it is no longer shared with this
  /// user.
  Stream<Project?> watchProject(String projectId);

  /// Fetches a snapshot of the shared project from Firestore (used on invite accept).
  Future<Project?> fetchProject(String projectId);
}
