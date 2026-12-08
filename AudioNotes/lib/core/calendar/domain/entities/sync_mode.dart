import '../../../../core/l10n/l10n.dart';

enum SyncMode {
  twoWay,
  appToCalendarOnly;

  String get label => switch (this) {
        SyncMode.twoWay => tr('Two-way'),
        SyncMode.appToCalendarOnly => tr('App → Calendar'),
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
