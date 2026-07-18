import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/auth/domain/entities/app_user.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../tasks/data/models/task_model.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';
import '../../domain/entities/project_invitation.dart';
import '../../domain/entities/project_member.dart';

class FirestoreSharedProjectDatasource {
  FirestoreSharedProjectDatasource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection(AppConstants.firestoreUsersCollection);

  CollectionReference<Map<String, dynamic>> get _sharedProjects =>
      _firestore.collection(AppConstants.firestoreSharedProjectsCollection);

  CollectionReference<Map<String, dynamic>> get _invitations =>
      _firestore.collection(AppConstants.firestoreInvitationsCollection);

  // ── User registration / lookup ──────────────────────────────────────────

  Future<void> registerUser(AppUser user, String firebaseUid) async {
    await _users.doc(firebaseUid).set({
      'email': user.email,
      'displayName': user.displayName,
      'photoUrl': user.photoUrl,
      'googleId': user.id,
      'registeredAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<Map<String, String>?> lookupUserByEmail(String email) async {
    final snap = await _users
        .where('email', isEqualTo: email.trim().toLowerCase())
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    final doc = snap.docs.first;
    final data = doc.data();
    return {
      'uid': doc.id,
      'displayName': data['displayName'] as String? ?? email.split('@').first,
    };
  }

  // ── Invitations ──────────────────────────────────────────────────────────

  Future<void> sendInvitation(ProjectInvitation invitation) async {
    // Prevent duplicate pending invitations for same project+email
    final existing = await _invitations
        .where('projectId', isEqualTo: invitation.projectId)
        .where('inviteeEmail', isEqualTo: invitation.inviteeEmail)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw const _DuplicateInvitationException();
    }

    await _invitations.doc(invitation.id).set(invitation.toFirestore());
  }

  Stream<List<ProjectInvitation>> watchInvitations(String userEmail) {
    return _invitations
        .where('inviteeEmail', isEqualTo: userEmail.trim().toLowerCase())
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ProjectInvitation.fromFirestore(d.id, d.data()))
            .where((inv) => !inv.isExpired)
            .toList());
  }

  Future<void> acceptInvitation(
    String invitationId,
    AppUser user,
    String firebaseUid,
  ) async {
    final invDoc = await _invitations.doc(invitationId).get();
    if (!invDoc.exists) return;

    final invitation =
        ProjectInvitation.fromFirestore(invitationId, invDoc.data()!);

    final member = ProjectMember(
      userId: firebaseUid,
      email: user.email,
      displayName: user.displayName,
      joinedAt: DateTime.now(),
    );

    await _firestore.runTransaction((tx) async {
      // Update invitation status
      tx.update(_invitations.doc(invitationId), {'status': 'accepted'});

      // Add member to shared project
      final projectRef = _sharedProjects.doc(invitation.projectId);
      tx.update(projectRef, {
        'memberIds': FieldValue.arrayUnion([firebaseUid]),
        'members.$firebaseUid': member.toMap(),
        'lastModified': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> declineInvitation(String invitationId) async {
    await _invitations.doc(invitationId).update({'status': 'declined'});
  }

  // ── Shared project lifecycle ─────────────────────────────────────────────

  Future<void> publishProject(
    Project project,
    AppUser owner,
    String firebaseUid,
  ) async {
    final ownerMember = ProjectMember(
      userId: firebaseUid,
      email: owner.email,
      displayName: owner.displayName,
      joinedAt: DateTime.now(),
    );

    await _sharedProjects.doc(project.id).set({
      'name': project.name,
      'color': project.color,
      'ownerId': firebaseUid,
      'ownerEmail': owner.email,
      'ownerDisplayName': owner.displayName,
      'memberIds': [firebaseUid],
      'members': {firebaseUid: ownerMember.toMap()},
      'createdAt': project.createdAt.millisecondsSinceEpoch,
      'lastModified': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateProjectMetadata(Project project) async {
    await _sharedProjects.doc(project.id).update({
      'name': project.name,
      'color': project.color,
      'lastModified': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeMember(
    String projectId,
    String memberFirebaseUid,
  ) async {
    await _sharedProjects.doc(projectId).update({
      'memberIds': FieldValue.arrayRemove([memberFirebaseUid]),
      'members.$memberFirebaseUid': FieldValue.delete(),
      'lastModified': FieldValue.serverTimestamp(),
    });
  }

  Future<void> stopSharing(String projectId) async {
    // Get all member UIDs first so we can notify via rule removal
    final doc = await _sharedProjects.doc(projectId).get();
    if (!doc.exists) return;

    // Delete the shared project document (cascade removes access for all members)
    await _sharedProjects.doc(projectId).delete();

    // Cancel outstanding pending invitations for this project
    final pendingInvites = await _invitations
        .where('projectId', isEqualTo: projectId)
        .where('status', isEqualTo: 'pending')
        .get();
    final batch = _firestore.batch();
    for (final d in pendingInvites.docs) {
      batch.update(d.reference, {'status': 'declined'});
    }
    await batch.commit();
  }

  // ── Task sync ────────────────────────────────────────────────────────────

  Future<void> syncTask(
    Task task,
    String projectId,
    String updatedByUid,
  ) async {
    final map = TaskModel.fromEntity(task).toMap();
    map['last_updated_by'] = updatedByUid;
    await _sharedProjects
        .doc(projectId)
        .collection('tasks')
        .doc(task.id)
        .set(map, SetOptions(merge: false));
  }

  Future<void> deleteTask(String taskId, String projectId) async {
    await _sharedProjects
        .doc(projectId)
        .collection('tasks')
        .doc(taskId)
        .delete();
  }

  Stream<List<Task>> watchTasks(String projectId) {
    return _sharedProjects
        .doc(projectId)
        .collection('tasks')
        .snapshots()
        .map((snap) => snap.docs.map((d) {
              final data = Map<String, dynamic>.from(d.data());
              data['id'] = d.id;
              return TaskModel.fromMap(data).toEntity();
            }).toList());
  }

  /// Downloads a snapshot of the shared project document (for accept-invite).
  Future<Project?> fetchProject(String projectId) async {
    final doc = await _sharedProjects.doc(projectId).get();
    if (!doc.exists) return null;
    final data = doc.data()!;

    final membersMap = (data['members'] as Map<String, dynamic>?) ?? {};
    final members = membersMap.values
        .map((v) => ProjectMember.fromMap(Map<String, dynamic>.from(v as Map)))
        .toList();

    return Project(
      id: projectId,
      name: data['name'] as String,
      color: (data['color'] as num?)?.toInt() ?? 0,
      createdAt: data['createdAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(data['createdAt'] as int)
          : DateTime.now(),
      ownerId: data['ownerId'] as String?,
      ownerEmail: data['ownerEmail'] as String?,
      ownerDisplayName: data['ownerDisplayName'] as String?,
      isShared: true,
      members: members,
    );
  }
}

class _DuplicateInvitationException implements Exception {
  const _DuplicateInvitationException();
  @override
  String toString() => 'DuplicateInvitationException';
}
