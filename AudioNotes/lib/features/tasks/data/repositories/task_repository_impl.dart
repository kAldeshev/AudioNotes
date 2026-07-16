import '../../domain/entities/task.dart';
import '../../domain/repositories/task_repository.dart';
import '../datasources/task_local_datasource.dart';
import '../models/task_model.dart';

class TaskRepositoryImpl implements TaskRepository {
  final TaskLocalDatasource _localDatasource;

  const TaskRepositoryImpl(this._localDatasource);

  @override
  Future<List<Task>> getTasks() async {
    final models = await _localDatasource.getAllTasks();
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<void> addTask(Task task) async {
    await _localDatasource.insertTask(TaskModel.fromEntity(task));
  }

  @override
  Future<void> updateTask(Task task) async {
    await _localDatasource.updateTask(TaskModel.fromEntity(task));
  }

  @override
  Future<void> deleteTask(String id) async {
    await _localDatasource.deleteTask(id);
  }
}
