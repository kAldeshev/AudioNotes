import '../entities/task.dart';
import '../repositories/task_repository.dart';

class ToggleTaskUseCase {
  final TaskRepository _repository;

  const ToggleTaskUseCase(this._repository);

  Future<void> call(Task task) {
    final toggled = task.copyWith(isCompleted: !task.isCompleted);
    return _repository.updateTask(toggled);
  }
}
