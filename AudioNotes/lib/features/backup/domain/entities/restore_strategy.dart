import '../../../../core/l10n/l10n.dart';

enum RestoreStrategy {
  replace,
  merge;

  String get label {
    switch (this) {
      case RestoreStrategy.replace:
        return tr('Replace');
      case RestoreStrategy.merge:
        return tr('Merge');
    }
  }

  String get description {
    switch (this) {
      case RestoreStrategy.replace:
        return tr('Delete all current data and replace with backup contents.');
      case RestoreStrategy.merge:
        return tr('Keep current data and add/update with backup contents.');
    }
  }
}
