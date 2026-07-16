import '../entities/task.dart';
import '../repositories/task_repository.dart';

class AddTaskUseCase {
  final TaskRepository _repository;

  const AddTaskUseCase(this._repository);

  Future<void> call(Task task) => _repository.addTask(task);
}
