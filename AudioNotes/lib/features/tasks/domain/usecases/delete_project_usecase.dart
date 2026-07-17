import '../repositories/project_repository.dart';

class DeleteProjectUseCase {
  final ProjectRepository _repository;
  const DeleteProjectUseCase(this._repository);

  Future<void> call(String id) => _repository.deleteProject(id);
}
