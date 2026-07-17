enum SyncMode {
  twoWay,
  appToCalendarOnly;

  String get label => switch (this) {
        SyncMode.twoWay => 'Two-way',
        SyncMode.appToCalendarOnly => 'App → Calendar',
      };

  static SyncMode fromString(String? s) {
    switch (s) {
      case 'appToCalendarOnly':
        return SyncMode.appToCalendarOnly;
      default:
        return SyncMode.twoWay;
    }
  }
}
