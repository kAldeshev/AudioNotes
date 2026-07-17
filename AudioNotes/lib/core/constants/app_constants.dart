abstract class AppConstants {
  static const String appName = 'AudioNotes';
  static const String dbName = 'audionotes.db';
  static const int dbVersion = 5;
  static const String inboxProjectId = 'inbox';
  static const String currentProjectPrefKey = 'current_project_id';

  // Calendar sync preferences
  static const String calendarSyncEnabledKey = 'calendar_sync_enabled';
  static const String calendarSyncModeKey = 'calendar_sync_mode';
  static const String voiceToDoCalendarIdKey = 'voice_todo_calendar_id';
  static const String lastFullSyncKey = 'calendar_last_full_sync';
  static const String voiceToDoCalendarName = 'Voice ToDo';
  static const String calendarAppTag = 'VoiceToDo';
  static const String calendarScope =
      'https://www.googleapis.com/auth/calendar';

  // Auth / onboarding preferences
  static const String onboardingCompletedKey = 'onboarding_completed';
  static const String offlineModeKey = 'offline_mode';
  static const String themeModeKey = 'theme_mode';
  static const String languageKey = 'app_language';
  static const String storedUserKey = 'app_user';

  // AI (pass via --dart-define=OPENAI_API_KEY=sk-... or --dart-define=ANTHROPIC_API_KEY=sk-ant-...)
  static const String openAiApiKey = String.fromEnvironment('OPENAI_API_KEY');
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
