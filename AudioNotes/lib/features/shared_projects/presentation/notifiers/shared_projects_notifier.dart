import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/auth/domain/entities/app_user.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../tasks/data/datasources/task_local_datasource.dart';
import '../../../tasks/data/models/task_model.dart';
import '../../../tasks/domain/entities/project.dart';
import '../../../tasks/domain/repositories/project_repository.dart';
import '../../../tasks/presentation/providers/providers.dart';
import '../../domain/entities/project_invitation.dart';
import '../../domain/entities/project_member.dart';
import '../../domain/repositories/shared_project_repository.dart';
import '../state/shared_projects_state.dart';

class SharedProjectsNotifier extends StateNotifier<SharedProjectsState> {
  SharedProjectsNotifier({
    required SharedProjectRepository repo,
    required TaskLocalDatasource localDatasource,
    required ProjectRepository projectRepo,
    required Ref ref,
  })  : _repo = repo,
        _localDatasource = localDatasource,
        _projectRepo = projectRepo,
        _ref = ref,
        super(const SharedProjectsState());

  final SharedProjectRepository _repo;
  final TaskLocalDatasource _localDatasource;
  final ProjectRepository _projectRepo;
  final Ref _ref;
  final _uuid = const Uuid();

  StreamSubscription<List<ProjectInvitation>>? _invitationsSub;
  final Map<String, StreamSubscription<List<dynamic>>> _taskSubs = {};

  AppUser? _currentUser;
  String? _firebaseUid;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  Future<void> init(AppUser user, String firebaseUid) async {
    if (_firebaseUid == firebaseUid) return; // already initialised for this uid
    _currentUser = user;
    _firebaseUid = firebaseUid;

    try {
      await _repo.registerUser(user, firebaseUid);
    } catch (_) {}

    unawaited(_invitationsSub?.cancel());
    _invitationsSub = _repo.watchInvitations(user.email).listen(
      (invitations) {
        if (mounted) state = state.copyWith(pendingInvitations: invitations);
      },
      onError: (_) {},
    );

    // Restart task listeners for projects already shared by this user
    try {
      final projects = await _projectRepo.getProjects();
      for (final p in projects) {
        if (p.isShared && !_taskSubs.containsKey(p.id)) {
          _startWatchingTasks(p.id);
        }
      }
    } catch (_) {}
  }

  Future<void> reset() async {
    _currentUser = null;
    _firebaseUid = null;
    await _invitationsSub?.cancel();
    _invitationsSub = null;
    for (final sub in _taskSubs.values) {
      await sub.cancel();
    }
    _taskSubs.clear();
    if (mounted) state = const SharedProjectsState();
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  Future<void> shareProject(Project project, String inviteeEmail) async {
    final user = _currentUser;
    final uid = _firebaseUid;
    if (user == null || uid == null) {
      state = state.copyWith(
        errorMessage: tr('You must be signed in to share projects.'),
      );
      return;
    }
    if (project.id == AppConstants.inboxProjectId) {
      state = state.copyWith(errorMessage: tr('The Inbox cannot be shared.'));
      return;
    }

    state = state.copyWith(
        isLoading: true, errorMessage: null, successMessage: null);

    try {
      final inviteeData =
          await _repo.lookupUserByEmail(inviteeEmail.trim().toLowerCase());
      if (inviteeData == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: tr("This user hasn't registered with Voice ToDo yet."),
        );
        return;
      }

      if (project.members.any(
          (m) => m.email.toLowerCase() == inviteeEmail.trim().toLowerCase())) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: tr('This person is already a member of the project.'),
        );
        return;
      }

      final now = DateTime.now();
      final invitation = ProjectInvitation(
        id: _uuid.v4(),
        projectId: project.id,
        projectName: project.name,
        projectColor: project.color,
        ownerId: uid,
        ownerEmail: user.email,
        ownerDisplayName: user.displayName,
        inviteeEmail: inviteeEmail.trim().toLowerCase(),
        status: InvitationStatus.pending,
        createdAt: now,
        expiresAt:
            now.add(const Duration(days: AppConstants.invitationExpiryDays)),
      );

      await _repo.sendInvitation(invitation);
      await _repo.publishProject(project, user, uid);

      final updated = project.copyWith(
        isShared: true,
        ownerId: uid,
        ownerEmail: user.email,
        ownerDisplayName: user.displayName,
        lastModified: now,
      );
      await _projectRepo.updateProject(updated);

      if (!_taskSubs.containsKey(project.id)) {
        _startWatchingTasks(project.id);
      }

      unawaited(_ref.read(projectsProvider.notifier).loadProjects());

      state = state.copyWith(
        isLoading: false,
        successMessage:
            tr('Invitation sent to {0}', {'0': inviteeEmail.trim()}),
      );
    } on Exception catch (e) {
      final msg = e.toString().contains('Duplicate')
          ? tr('An invitation has already been sent to this address.')
          : tr('Failed to share project. Please try again.');
      state = state.copyWith(isLoading: false, errorMessage: msg);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: tr('Failed to share project. Please try again.'),
      );
    }
  }

  Future<void> acceptInvitation(ProjectInvitation invitation) async {
    final user = _currentUser;
    final uid = _firebaseUid;
    if (user == null || uid == null) {
      state = state.copyWith(
          errorMessage: tr('You must be signed in to accept invitations.'));
      return;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      await _repo.acceptInvitation(invitation.id, user, uid);

      final remoteProject = await _repo.fetchProject(invitation.projectId);

      final now = DateTime.now();
      final project = remoteProject ??
          Project(
            id: invitation.projectId,
            name: invitation.projectName,
            color: invitation.projectColor,
            createdAt: now,
            ownerId: invitation.ownerId,
            ownerEmail: invitation.ownerEmail,
            ownerDisplayName: invitation.ownerDisplayName,
            isShared: true,
            members: [
              ProjectMember(
                userId: invitation.ownerId,
                email: invitation.ownerEmail,
                displayName: invitation.ownerDisplayName,
                joinedAt: now,
              ),
              ProjectMember(
                userId: uid,
                email: user.email,
                displayName: user.displayName,
                joinedAt: now,
              ),
            ],
          );

      try {
        await _projectRepo.addProject(project);
      } catch (_) {
        try {
          await _projectRepo.updateProject(project);
        } catch (_) {}
      }

      // First snapshot from watchTasks will populate SQLite tasks
      _startWatchingTasks(invitation.projectId);

      state = state.copyWith(
        isLoading: false,
        pendingInvitations: state.pendingInvitations
            .where((i) => i.id != invitation.id)
            .toList(),
        successMessage: tr('You joined "{0}"', {'0': invitation.projectName}),
      );

      unawaited(_ref.read(projectsProvider.notifier).loadProjects());
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: tr('Failed to accept invitation. Please try again.'),
      );
    }
  }

  Future<void> declineInvitation(ProjectInvitation invitation) async {
    try {
      await _repo.declineInvitation(invitation.id);
      state = state.copyWith(
        pendingInvitations: state.pendingInvitations
            .where((i) => i.id != invitation.id)
            .toList(),
      );
    } catch (_) {
      state = state.copyWith(errorMessage: tr('Failed to decline invitation.'));
    }
  }

  Future<void> stopSharing(Project project) async {
    final uid = _firebaseUid;
    if (uid == null) return;
    if (project.ownerId != uid) {
      state =
          state.copyWith(errorMessage: tr('Only the owner can stop sharing.'));
      return;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      await _repo.stopSharing(project.id);

      await _taskSubs[project.id]?.cancel();
      _taskSubs.remove(project.id);

      final updated = project.copyWith(
        isShared: false,
        ownerId: null,
        ownerEmail: null,
        ownerDisplayName: null,
        members: [],
        lastModified: DateTime.now(),
      );
      await _projectRepo.updateProject(updated);

      unawaited(_ref.read(projectsProvider.notifier).loadProjects());

      state = state.copyWith(
          isLoading: false, successMessage: tr('Sharing stopped.'));
    } catch (_) {
      state = state.copyWith(
          isLoading: false, errorMessage: tr('Failed to stop sharing.'));
    }
  }

  Future<void> removeMember(Project project, String memberFirebaseUid) async {
    final uid = _firebaseUid;
    if (uid == null || project.ownerId != uid) return;

    try {
      await _repo.removeMember(project.id, memberFirebaseUid);
      final updated = project.copyWith(
        members: project.members
            .where((m) => m.userId != memberFirebaseUid)
            .toList(),
        lastModified: DateTime.now(),
      );
      await _projectRepo.updateProject(updated);
      unawaited(_ref.read(projectsProvider.notifier).loadProjects());
    } catch (_) {
      state = state.copyWith(errorMessage: tr('Failed to remove member.'));
    }
  }

  void clearMessages() {
    state = state.copyWith(errorMessage: null, successMessage: null);
  }

  // ── Internal ───────────────────────────────────────────────────────────────

  void _startWatchingTasks(String projectId) {
    _taskSubs[projectId]?.cancel();
    _taskSubs[projectId] = _repo.watchTasks(projectId).listen(
      (tasks) async {
        for (final task in tasks) {
          try {
            await _localDatasource.upsertTask(TaskModel.fromEntity(task));
          } catch (_) {}
        }
        if (mounted) {
          unawaited(_ref.read(tasksProvider.notifier).loadTasks());
        }
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _invitationsSub?.cancel();
    for (final sub in _taskSubs.values) {
      sub.cancel();
    }
    super.dispose();
  }
}
