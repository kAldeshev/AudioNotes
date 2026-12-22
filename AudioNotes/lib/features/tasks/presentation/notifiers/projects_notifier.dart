import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/project.dart';
import '../../domain/usecases/add_project_usecase.dart';
import '../../domain/usecases/delete_project_usecase.dart';
import '../../domain/usecases/get_projects_usecase.dart';
import '../../domain/usecases/update_project_usecase.dart';
import '../state/projects_state.dart';

class ProjectsNotifier extends StateNotifier<ProjectsState> {
  final GetProjectsUseCase _getProjects;
  final AddProjectUseCase _addProject;
  final UpdateProjectUseCase _updateProject;
  final DeleteProjectUseCase _deleteProject;

  /// Tells the other members about a new name.
  final Future<void> Function(Project project)? _onSharedRenamed;
  final Uuid _uuid;

  ProjectsNotifier({
    required GetProjectsUseCase getProjects,
    required AddProjectUseCase addProject,
    required UpdateProjectUseCase updateProject,
    required DeleteProjectUseCase deleteProject,
    Future<void> Function(Project project)? onSharedRenamed,
  })  : _getProjects = getProjects,
        _addProject = addProject,
        _updateProject = updateProject,
        _deleteProject = deleteProject,
        _onSharedRenamed = onSharedRenamed,
        _uuid = const Uuid(),
        super(const ProjectsState()) {
    loadProjects();
  }

  Future<void> loadProjects() async {
    state = state.copyWith(isLoading: true);
    try {
      final projects = await _getProjects();
      state = state.copyWith(projects: projects, isLoading: false);
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<Project?> createProject(String name, int color) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;

    final project = Project(
      id: _uuid.v4(),
      name: trimmed,
      createdAt: DateTime.now(),
      color: color,
    );

    state = state.copyWith(projects: [...state.projects, project]);

    try {
      await _addProject(project);
      return project;
    } catch (_) {
      state = state.copyWith(
        projects: state.projects.where((p) => p.id != project.id).toList(),
      );
      return null;
    }
  }

  Future<void> renameProject(Project project, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;

    final updated = project.copyWith(name: trimmed);
    state = state.copyWith(
      projects:
          state.projects.map((p) => p.id == project.id ? updated : p).toList(),
    );

    try {
      await _updateProject(updated);
    } catch (_) {
      state = state.copyWith(
        projects: state.projects
            .map((p) => p.id == project.id ? project : p)
            .toList(),
      );
      return;
    }
    if (updated.isShared) {
      unawaited(_onSharedRenamed?.call(updated).catchError((_) {}));
    }
  }

  Future<void> deleteProject(Project project) async {
    final prev = List<Project>.from(state.projects);
    state = state.copyWith(
      projects: state.projects.where((p) => p.id != project.id).toList(),
    );

    try {
      await _deleteProject(project.id);
    } catch (_) {
      state = state.copyWith(projects: prev);
    }
  }
}
