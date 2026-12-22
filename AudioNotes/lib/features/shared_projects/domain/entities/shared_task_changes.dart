import '../../../tasks/domain/entities/task.dart';

/// What changed in a shared project since the last update.
class SharedTaskChanges {
  const SharedTaskChanges({this.saved = const [], this.removed = const []});

  final List<Task> saved;

  /// Ids of deleted tasks.
  final List<String> removed;
}
