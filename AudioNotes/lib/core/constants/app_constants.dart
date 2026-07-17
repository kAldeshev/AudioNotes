abstract class AppConstants {
  static const String appName = 'AudioNotes';
  static const String dbName = 'audionotes.db';
  static const int dbVersion = 4;
  static const String inboxProjectId = 'inbox';
  static const String currentProjectPrefKey = 'current_project_id';

  // AI (pass via --dart-define=OPENAI_API_KEY=sk-... or --dart-define=ANTHROPIC_API_KEY=sk-ant-...)
  static const String openAiApiKey =
      String.fromEnvironment('OPENAI_API_KEY');
  static const String anthropicApiKey =
      String.fromEnvironment('ANTHROPIC_API_KEY');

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
