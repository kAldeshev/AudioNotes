enum RestoreStrategy {
  replace,
  merge;

  String get label {
    switch (this) {
      case RestoreStrategy.replace:
        return 'Replace';
      case RestoreStrategy.merge:
        return 'Merge';
    }
  }

  String get description {
    switch (this) {
      case RestoreStrategy.replace:
        return 'Delete all current data and replace with backup contents.';
      case RestoreStrategy.merge:
        return 'Keep current data and add/update with backup contents.';
    }
  }
}
