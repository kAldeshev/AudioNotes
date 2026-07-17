import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'app.dart';
import 'features/tasks/data/services/reminder_service_impl.dart';
import 'features/tasks/presentation/providers/providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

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

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        reminderServiceProvider.overrideWithValue(reminderService),
      ],
      child: const AudioNotesApp(),
    ),
  );
}
