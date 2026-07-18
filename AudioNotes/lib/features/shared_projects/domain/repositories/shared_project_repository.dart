import '../../../../core/auth/domain/entities/app_user.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';
import '../entities/project_invitation.dart';

abstract class SharedProjectRepository {
  // ── User registration / lookup ──────────────────────────────────────────

  /// Registers or updates the current user document in Firestore.
  Future<void> registerUser(AppUser user, String firebaseUid);

  /// Looks up a Voice ToDo user by email.
  /// Returns {uid, displayName} or null if the email is not registered.
  Future<Map<String, String>?> lookupUserByEmail(String email);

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

  /// Creates or overwrites the shared project document in Firestore.
  Future<void> publishProject(
    Project project,
    AppUser owner,
    String firebaseUid,
  );

  /// Updates project name/color in Firestore.
  Future<void> updateProjectMetadata(Project project);

  /// Removes a member from the shared project.
  Future<void> removeMember(String projectId, String memberFirebaseUid);

  /// Deletes the shared project from Firestore (owner only).
  Future<void> stopSharing(String projectId);

  // ── Task sync ────────────────────────────────────────────────────────────

  /// Creates or updates a task in the shared project's tasks subcollection.
  Future<void> syncTask(Task task, String projectId, String updatedByUid);

  /// Deletes a task from the shared project's tasks subcollection.
  Future<void> deleteTask(String taskId, String projectId);

  /// Real-time stream of tasks for a shared project.
  Stream<List<Task>> watchTasks(String projectId);

  /// Fetches a snapshot of the shared project from Firestore (used on invite accept).
  Future<Project?> fetchProject(String projectId);
}
