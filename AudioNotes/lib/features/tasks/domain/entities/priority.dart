import '../../../../core/l10n/l10n.dart';

enum TaskPriority {
  none('None'),
  low('Low'),
  medium('Medium'),
  high('High');

  const TaskPriority(this._english);

  final String _english;

  String get label => tr(_english);
}
