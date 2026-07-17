import '../../domain/entities/project.dart';
import '../../domain/repositories/project_repository.dart';
import '../datasources/project_local_datasource.dart';
import '../models/project_model.dart';

class ProjectRepositoryImpl implements ProjectRepository {
  final ProjectLocalDatasource _datasource;

  const ProjectRepositoryImpl(this._datasource);

  @override
  Future<List<Project>> getProjects() async {
    final models = await _datasource.getAllProjects();
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<void> addProject(Project project) async {
    await _datasource.insertProject(ProjectModel.fromEntity(project));
  }

  @override
  Future<void> updateProject(Project project) async {
    await _datasource.updateProject(ProjectModel.fromEntity(project));
  }

  @override
  Future<void> deleteProject(String id) async {
    await _datasource.migrateTasksToInbox(id);
    await _datasource.deleteProject(id);
  }
}
