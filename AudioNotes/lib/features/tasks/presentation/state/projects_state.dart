import 'package:equatable/equatable.dart';

import '../../domain/entities/project.dart';

class ProjectsState extends Equatable {
  final List<Project> projects;
  final bool isLoading;

  const ProjectsState({
    this.projects = const [],
    this.isLoading = false,
  });

  ProjectsState copyWith({
    List<Project>? projects,
    bool? isLoading,
  }) =>
      ProjectsState(
        projects: projects ?? this.projects,
        isLoading: isLoading ?? this.isLoading,
      );

  @override
  List<Object?> get props => [projects, isLoading];
}
