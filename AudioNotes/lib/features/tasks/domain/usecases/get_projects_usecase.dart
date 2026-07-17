import '../entities/project.dart';
import '../repositories/project_repository.dart';

class GetProjectsUseCase {
  final ProjectRepository _repository;
  const GetProjectsUseCase(this._repository);

  Future<List<Project>> call() => _repository.getProjects();
}
