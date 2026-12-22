import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'app.dart';
import 'features/ai_insights/data/services/ai_key_store.dart';
import 'features/tasks/data/services/reminder_service_impl.dart';
import 'features/tasks/presentation/providers/providers.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Month and weekday names for both interface languages.
  await initializeDateFormatting('en');
  await initializeDateFormatting('ru');

  // Widget tap: register app group so HomeWidget.widgetClicked fires on launch
  await HomeWidget.setAppGroupId('group.com.audionotes.audio_notes');

  // Firebase — Shared Projects backend. Gracefully skipped if placeholder config.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  } catch (_) {
    // Placeholder config or initialisation failure — Shared Projects unavailable.
  }

  // Timezone — fallback to UTC if device returns unrecognised name
  tz_data.initializeTimeZones();
  try {
    final timezoneName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezoneName));
  } catch (_) {
    tz.setLocalLocation(tz.UTC);
  }

  // Notifications — don't crash the app if init fails
  final reminderService = ReminderServiceImpl();
  try {
    await reminderService.initialize();
    await reminderService.requestPermission();
  } catch (_) {}

  final prefs = await SharedPreferences.getInstance();
  final aiKeys = AiKeyStore(const FlutterSecureStorage());
  await aiKeys.load(prefs);

  // Check whether the app was cold-started by a widget tap
  final launchUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
  final launchedFromWidget = launchUri != null;

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      reminderServiceProvider.overrideWithValue(reminderService),
      aiKeyStoreProvider.overrideWithValue(aiKeys),
    ],
  );

  // Listen for widget taps while the app is running (resume from background)
  HomeWidget.widgetClicked.listen((uri) {
    container.read(widgetLaunchProvider.notifier).state =
        WidgetLaunch.fromUri(uri);
  });

  if (launchedFromWidget) {
    container.read(widgetLaunchProvider.notifier).state =
        WidgetLaunch.fromUri(launchUri);
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const AudioNotesApp(),
    ),
  );
}
