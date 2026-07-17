import '../entities/project.dart';
import '../repositories/project_repository.dart';

class UpdateProjectUseCase {
  final ProjectRepository _repository;
  const UpdateProjectUseCase(this._repository);

  Future<void> call(Project project) => _repository.updateProject(project);
}
