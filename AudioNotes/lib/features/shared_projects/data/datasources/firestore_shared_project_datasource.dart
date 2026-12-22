import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/auth/domain/entities/app_user.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../tasks/data/models/task_model.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/entities/task.dart';
import '../../domain/entities/project_invitation.dart';
import '../../domain/entities/project_member.dart';
import '../../domain/entities/shared_task_changes.dart';

class FirestoreSharedProjectDatasource {
  FirestoreSharedProjectDatasource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection(AppConstants.firestoreUsersCollection);

  CollectionReference<Map<String, dynamic>> get _sharedProjects =>
      _firestore.collection(AppConstants.firestoreSharedProjectsCollection);

  CollectionReference<Map<String, dynamic>> get _invitations =>
      _firestore.collection(AppConstants.firestoreInvitationsCollection);

  CollectionReference<Map<String, dynamic>> get _userLookup =>
      _firestore.collection(AppConstants.firestoreUserLookupCollection);

  /// Firestore accepts at most 500 writes in one batch.
  static const _batchSize = 400;

  static String _normalized(String email) => email.trim().toLowerCase();

  /// The same hash as in firestore.rules.
  static String emailHash(String email) =>
      sha256.convert(utf8.encode(_normalized(email))).toString();

  /// One invitation per person and project; the rules rely on this id.
  static String invitationId(String projectId, String inviteeEmail) =>
      '${projectId}_${emailHash(inviteeEmail)}';

  // ── User registration / lookup ──────────────────────────────────────────

  Future<void> registerUser(AppUser user, String firebaseUid) async {
    await _users.doc(firebaseUid).set({
      'email': user.email,
      'displayName': user.displayName,
      'photoUrl': user.photoUrl,
      'googleId': user.id,
      'registeredAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _userLookup.doc(emailHash(user.email)).set({'uid': firebaseUid});
  }

  Future<bool> isRegistered(String email) async =>
      (await _userLookup.doc(emailHash(email)).get()).exists;

  // ── Invitations ──────────────────────────────────────────────────────────

  Future<void> sendInvitation(ProjectInvitation invitation) async {
    final ref = _invitations
        .doc(invitationId(invitation.projectId, invitation.inviteeEmail));
    final existing = await ref.get();
    final data = existing.data();
    if (data != null) {
      final previous = ProjectInvitation.fromFirestore(existing.id, data);
      if (previous.status == InvitationStatus.pending && !previous.isExpired) {
        throw const _DuplicateInvitationException();
      }
    }
    await ref.set(invitation.toFirestore());
  }

  Stream<List<ProjectInvitation>> watchInvitations(String userEmail) {
    return _invitations
        .where('inviteeEmail', isEqualTo: _normalized(userEmail))
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snap) => [
              for (final d in snap.docs)
                if (_parseInvitation(d) case final inv? when !inv.isExpired)
                  inv,
            ]);
  }

  /// Null for a broken document: it must not hide the other invitations.
  ProjectInvitation? _parseInvitation(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    try {
      return ProjectInvitation.fromFirestore(doc.id, doc.data());
    } catch (_) {
      return null;
    }
  }

  Future<void> acceptInvitation(
    String invitationId,
    AppUser user,
    String firebaseUid,
  ) async {
    final invDoc = await _invitations.doc(invitationId).get();
    if (!invDoc.exists) throw StateError('The invitation is gone.');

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

  /// Creates the shared project with its owner as the only member. A project
  /// that is already there keeps its members.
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

    final ref = _sharedProjects.doc(project.id);
    if ((await ref.get()).exists) return updateProjectMetadata(project);

    await ref.set({
      'name': project.name,
      'color': project.color,
      'ownerId': firebaseUid,
      'ownerEmail': owner.email,
      'ownerDisplayName': owner.displayName,
      'memberIds': [firebaseUid],
      'members': {firebaseUid: ownerMember.toMap()},
      'createdAt': project.createdAt.millisecondsSinceEpoch,
      'lastModified': FieldValue.serverTimestamp(),
    });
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

  /// Tasks go before the project: deleting a document keeps its
  /// subcollections, and whoever recreated the project could read them.
  /// The project goes last, so an interrupted run can be repeated.
  Future<void> stopSharing(String projectId, String ownerUid) async {
    final ref = _sharedProjects.doc(projectId);
    final doc = await ref.get();
    if (!doc.exists) return;

    // Members lose access first, so they cannot add tasks meanwhile.
    final members = doc.data()?['members'] as Map<String, dynamic>? ?? {};
    await ref.update({
      'memberIds': [ownerUid],
      'members': {
        if (members.containsKey(ownerUid)) ownerUid: members[ownerUid],
      },
      'lastModified': FieldValue.serverTimestamp(),
    });

    final invitations = await _invitations
        .where('ownerId', isEqualTo: ownerUid)
        .where('projectId', isEqualTo: projectId)
        .get(const GetOptions(source: Source.server));
    final tasks = await ref
        .collection('tasks')
        .get(const GetOptions(source: Source.server));
    await _inBatches(
      [...invitations.docs, ...tasks.docs],
      (batch, d) => batch.delete(d.reference),
    );
    await ref.delete();
  }

  Future<void> _inBatches<T>(
    List<T> items,
    void Function(WriteBatch batch, T item) write,
  ) async {
    for (var i = 0; i < items.length; i += _batchSize) {
      final batch = _firestore.batch();
      for (final item in items.skip(i).take(_batchSize)) {
        write(batch, item);
      }
      await batch.commit();
    }
  }

  // ── Task sync ────────────────────────────────────────────────────────────

  Future<void> syncTask(
    Task task,
    String projectId,
    String updatedByUid,
  ) =>
      _sharedProjects
          .doc(projectId)
          .collection('tasks')
          .doc(task.id)
          .set(_taskData(task, updatedByUid));

  Future<void> uploadTasks(
    List<Task> tasks,
    String projectId,
    String updatedByUid,
  ) {
    final collection = _sharedProjects.doc(projectId).collection('tasks');
    return _inBatches(
      tasks,
      (batch, t) => batch.set(collection.doc(t.id), _taskData(t, updatedByUid)),
    );
  }

  /// Calendar links belong to this user's own calendar and stay local.
  Map<String, dynamic> _taskData(Task task, String updatedByUid) =>
      TaskModel.fromEntity(task).toMap()
        ..remove('calendar_event_id')
        ..remove('calendar_sync_state')
        ..remove('last_synced')
        ..['last_updated_by'] = updatedByUid;

  Future<void> deleteTask(String taskId, String projectId) async {
    await _sharedProjects
        .doc(projectId)
        .collection('tasks')
        .doc(taskId)
        .delete();
  }

  /// Changes since the last snapshot; the first one holds every task. With
  /// offline persistence it also reports tasks deleted while the app was off.
  Stream<SharedTaskChanges> watchTasks(String projectId) {
    return _sharedProjects
        .doc(projectId)
        .collection('tasks')
        .snapshots()
        .map((snap) {
      final saved = <Task>[];
      final removed = <String>[];
      for (final change in snap.docChanges) {
        if (change.type == DocumentChangeType.removed) {
          removed.add(change.doc.id);
          continue;
        }
        try {
          saved.add(TaskModel.fromMap({
            ...?change.doc.data(),
            'id': change.doc.id,
            'project_id': projectId,
          }).toEntity());
        } catch (_) {
          // One broken task must not stop the others.
        }
      }
      return SharedTaskChanges(saved: saved, removed: removed);
    });
  }

  /// The project as it changes; null once it is no longer shared with this
  /// user.
  Stream<Project?> watchProject(String projectId) => _sharedProjects
      .doc(projectId)
      .snapshots()
      // Offline, a project missing from the cache is unknown, not deleted.
      .where((doc) => doc.exists || !doc.metadata.isFromCache)
      .map(_parseProject)
      .transform(StreamTransformer.fromHandlers(
        handleError: (error, stack, sink) {
          // Signing out is refused too, but the project is still shared.
          if (error is FirebaseException &&
              error.code == 'permission-denied' &&
              FirebaseAuth.instance.currentUser != null) {
            sink.add(null);
          } else {
            sink.addError(error, stack);
          }
        },
      ));

  /// Downloads a snapshot of the shared project document (for accept-invite).
  Future<Project?> fetchProject(String projectId) async =>
      _parseProject(await _sharedProjects.doc(projectId).get());

  Project? _parseProject(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) return null;

    final membersMap = (data['members'] as Map<String, dynamic>?) ?? {};
    final members = membersMap.values
        .map((v) => ProjectMember.fromMap(Map<String, dynamic>.from(v as Map)))
        .toList();

    return Project(
      id: doc.id,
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
