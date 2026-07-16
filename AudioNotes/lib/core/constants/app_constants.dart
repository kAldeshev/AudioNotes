abstract class AppConstants {
  static const String appName = 'AudioNotes';
  static const String dbName = 'audionotes.db';
  static const int dbVersion = 1;

  // Voice recognition
  static const Duration listenTimeout = Duration(seconds: 30);
  static const Duration pauseTimeout = Duration(seconds: 3);
  static const String defaultLocale = 'ru_RU';

  // UI
  static const double fabSize = 72.0;
  static const Duration animationFast = Duration(milliseconds: 200);
  static const Duration animationNormal = Duration(milliseconds: 350);
  static const Duration animationSlow = Duration(milliseconds: 600);
}
