import '../../../../core/auth/domain/entities/app_user.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';
import '../../domain/entities/project_invitation.dart';
import '../../domain/repositories/shared_project_repository.dart';
import '../datasources/firestore_shared_project_datasource.dart';

class SharedProjectRepositoryImpl implements SharedProjectRepository {
  const SharedProjectRepositoryImpl(this._datasource);

  final FirestoreSharedProjectDatasource _datasource;

  @override
  Future<void> registerUser(AppUser user, String firebaseUid) =>
      _datasource.registerUser(user, firebaseUid);

  @override
  Future<Map<String, String>?> lookupUserByEmail(String email) =>
      _datasource.lookupUserByEmail(email);

  @override
  Future<void> sendInvitation(ProjectInvitation invitation) =>
      _datasource.sendInvitation(invitation);

  @override
  Stream<List<ProjectInvitation>> watchInvitations(String userEmail) =>
      _datasource.watchInvitations(userEmail);

  @override
  Future<void> acceptInvitation(
    String invitationId,
    AppUser user,
    String firebaseUid,
  ) =>
      _datasource.acceptInvitation(invitationId, user, firebaseUid);

  @override
  Future<void> declineInvitation(String invitationId) =>
      _datasource.declineInvitation(invitationId);

  @override
  Future<void> publishProject(
    Project project,
    AppUser owner,
    String firebaseUid,
  ) =>
      _datasource.publishProject(project, owner, firebaseUid);

  @override
  Future<void> updateProjectMetadata(Project project) =>
      _datasource.updateProjectMetadata(project);

  @override
  Future<void> removeMember(String projectId, String memberFirebaseUid) =>
      _datasource.removeMember(projectId, memberFirebaseUid);

  @override
  Future<void> stopSharing(String projectId) =>
      _datasource.stopSharing(projectId);

  @override
  Future<void> syncTask(Task task, String projectId, String updatedByUid) =>
      _datasource.syncTask(task, projectId, updatedByUid);

  @override
  Future<void> deleteTask(String taskId, String projectId) =>
      _datasource.deleteTask(taskId, projectId);

  @override
  Stream<List<Task>> watchTasks(String projectId) =>
      _datasource.watchTasks(projectId);

  @override
  Future<Project?> fetchProject(String projectId) =>
      _datasource.fetchProject(projectId);
}
