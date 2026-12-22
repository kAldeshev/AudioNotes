abstract class AppConstants {
  static const String appName = 'AudioNotes';
  static const String dbName = 'audionotes.db';
  static const int dbVersion = 12;
  static const String inboxProjectId = 'inbox';
  static const String currentProjectPrefKey = 'current_project_id';

  // Calendar sync preferences
  static const String calendarSyncEnabledKey = 'calendar_sync_enabled';
  static const String calendarSyncModeKey = 'calendar_sync_mode';
  static const String voiceToDoCalendarIdKey = 'voice_todo_calendar_id';
  static const String lastFullSyncKey = 'calendar_last_full_sync';
  static const String calendarFilledIdKey = 'calendar_filled_id';
  static const String calendarLastErrorKey = 'calendar_last_error';
  static const String voiceToDoCalendarName = 'Voice ToDo';
  static const String calendarAppTag = 'VoiceToDo';
  static const String calendarScope =
      'https://www.googleapis.com/auth/calendar';

  // Notion sync
  static const String notionDataSourceIdKey = 'notion_data_source_id';
  static const String notionConnectedKey = 'notion_connected';
  static const String notionProjectDatabasesKey = 'notion_project_databases';
  static const String notionTrackersKey = 'notion_trackers';
  static const String notionDatabaseTitleKey = 'notion_database_title';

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
  static const Duration listenTimeout = Duration(seconds: 60);
  static const Duration pauseTimeout = Duration(seconds: 5);
  static const Duration maxRecordingDuration = Duration(minutes: 1);

  /// Recognition language: 'auto' (Russian and English, detected while
  /// speaking), 'ru' or 'en'.
  static const String voiceLanguageKey = 'voice_language';

  /// How large task cards are drawn: 0.85, 1.0 or 1.15.
  static const String cardScaleKey = 'card_scale';

  /// The first day of the week strip: DateTime.monday or DateTime.sunday.
  static const String weekStartKey = 'week_start';
  static const String subtasksOnTopKey = 'subtasks_on_top';

  // Google Drive backup
  static const String driveScope = 'https://www.googleapis.com/auth/drive.file';
  static const String driveFolderRoot = 'VoiceToDo';
  static const String driveFolderBackups = 'Backups';
  static const String driveFolderExports = 'Exports';
  static const String driveFolderLogs = 'Logs';
  static const int backupRetentionCount = 30;

  // Backup SharedPreferences keys
  static const String backupEnabledKey = 'backup_enabled';
  static const String backupFrequencyKey = 'backup_frequency';
  static const String backupEncryptionEnabledKey = 'backup_encryption_enabled';
  static const String backupDriveAuthorizedKey = 'backup_drive_authorized';
  static const String lastBackupTimeKey = 'last_backup_time';
  static const String lastDataHashKey = 'last_data_hash';
  static const String driveRootFolderIdKey = 'drive_root_folder_id';
  static const String driveBackupsFolderIdKey = 'drive_backups_folder_id';
  static const String driveExportsFolderIdKey = 'drive_exports_folder_id';

  // Firestore — Shared Projects
  static const String firestoreUsersCollection = 'users';
  static const String firestoreUserLookupCollection = 'user_lookup';
  static const String firestoreSharedProjectsCollection = 'shared_projects';
  static const String firestoreInvitationsCollection = 'invitations';
  static const int invitationExpiryDays = 30;

  // AI Insights SharedPreferences keys
  static const String aiEnabledKey = 'ai_insights_enabled';
  static const String aiProviderTypeKey = 'ai_provider_type';
  static const String aiModelKey = 'ai_model';
  static const String aiHistoryEnabledKey = 'ai_history_enabled';

  /// Where versions up to 2.4.4 kept one key for all providers, unencrypted.
  static const String legacyAiApiKeyKey = 'ai_api_key_override';

  /// NVIDIA's OpenAI-compatible API; a free key comes from build.nvidia.com.
  static const String nvidiaBaseUrl = 'https://integrate.api.nvidia.com/v1';
  static const String nvidiaDefaultModel = 'meta/llama-3.3-70b-instruct';

  // Home screen widget
  static const String widgetTodayCountKey = 'widget_today_count';
  static const String widgetAndroidName = 'AudioNotesMediumWidget';

  // Update banner: the version swiped away and when
  static const String updateDismissedVersionKey = 'update_dismissed_version';
  static const String updateDismissedAtKey = 'update_dismissed_at';

  // Reminders that repeat until a high-priority task is done
  static const String persistentRemindersEnabledKey =
      'persistent_reminders_enabled';
  static const String persistentRemindersIntervalKey =
      'persistent_reminders_interval_min';
  static const String persistentRemindersRepeatsKey =
      'persistent_reminders_repeats';

  // Ways to add a task shown on the task list
  static const String manualInputEnabledKey = 'input_manual_enabled';
  static const String voiceInputEnabledKey = 'input_voice_enabled';
  static const String oneLineInputEnabledKey = 'input_one_line_enabled';

  // UI
  static const double fabSize = 72.0;
  static const Duration animationFast = Duration(milliseconds: 200);
  static const Duration animationNormal = Duration(milliseconds: 350);
  static const Duration animationSlow = Duration(milliseconds: 600);
}
