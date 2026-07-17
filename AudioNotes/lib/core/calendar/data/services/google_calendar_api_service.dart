import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../features/tasks/domain/entities/task.dart';

class GoogleCalendarApiService {
  final GoogleSignIn _googleSignIn;
  SharedPreferences? _prefs;

  GoogleCalendarApiService(this._googleSignIn);

  Future<CalendarApi?> _getApi() async {
    final client = await _googleSignIn.authenticatedClient();
    if (client == null) return null;
    return CalendarApi(client);
  }

  Future<SharedPreferences> get _sharedPrefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<String?> ensureVoiceToDoCalendar() async {
    final prefs = await _sharedPrefs;
    final cached = prefs.getString(AppConstants.voiceToDoCalendarIdKey);
    if (cached != null) return cached;

    final api = await _getApi();
    if (api == null) return null;

    try {
      final list = await api.calendarList.list();
      final existing = list.items?.firstWhere(
        (c) => c.summary == AppConstants.voiceToDoCalendarName,
        orElse: () => CalendarListEntry(),
      );

      if (existing?.id != null) {
        await prefs.setString(
            AppConstants.voiceToDoCalendarIdKey, existing!.id!);
        return existing.id;
      }

      final created = await api.calendars.insert(
        Calendar()..summary = AppConstants.voiceToDoCalendarName,
      );

      if (created.id != null) {
        await prefs.setString(AppConstants.voiceToDoCalendarIdKey, created.id!);
      }
      return created.id;
    } catch (_) {
      return null;
    }
  }

  Future<String?> createEvent(String calendarId, Task task) async {
    if (task.reminderAt == null) return null;
    final api = await _getApi();
    if (api == null) return null;

    try {
      final start = task.reminderAt!.toUtc();
      final end = start.add(const Duration(minutes: 30));

      final event = Event()
        ..summary = task.title
        ..description = _buildDescription(task)
        ..start = (EventDateTime()..dateTime = start)
        ..end = (EventDateTime()..dateTime = end)
        ..extendedProperties = (EventExtendedProperties()
          ..private = {
            'taskId': task.id,
            'projectId': task.projectId,
            'application': AppConstants.calendarAppTag,
          });

      final result = await api.events.insert(event, calendarId);
      return result.id;
    } catch (_) {
      return null;
    }
  }

  Future<bool> updateEvent(String calendarId, String eventId, Task task) async {
    if (task.reminderAt == null) return false;
    final api = await _getApi();
    if (api == null) return false;

    try {
      final existing = await api.events.get(calendarId, eventId);
      final start = task.reminderAt!.toUtc();
      final end = start.add(const Duration(minutes: 30));

      existing
        ..summary = task.title
        ..description = _buildDescription(task)
        ..start = (EventDateTime()..dateTime = start)
        ..end = (EventDateTime()..dateTime = end);

      await api.events.patch(existing, calendarId, eventId);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteEvent(String calendarId, String eventId) async {
    final api = await _getApi();
    if (api == null) return false;

    try {
      await api.events.delete(calendarId, eventId);
      return true;
    } on DetailedApiRequestError catch (e) {
      if (e.status == 404 || e.status == 410) return true;
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<List<Event>> fetchAppEvents(
    String calendarId, {
    DateTime? updatedMin,
  }) async {
    final api = await _getApi();
    if (api == null) return [];

    try {
      final result = await api.events.list(
        calendarId,
        privateExtendedProperty: [
          'application=${AppConstants.calendarAppTag}',
        ],
        showDeleted: true,
        singleEvents: true,
        updatedMin: updatedMin?.toUtc(),
        maxResults: 500,
      );
      return result.items ?? [];
    } catch (_) {
      return [];
    }
  }

  String _buildDescription(Task task) {
    final buf = StringBuffer();
    buf.writeln('Project: ${task.projectId}');
    buf.writeln('Priority: ${task.priority.name}');
    buf.writeln('Category: ${task.category.name}');
    if (task.subtasks.isNotEmpty) {
      buf.writeln('Subtasks:');
      for (final s in task.subtasks) {
        final check = s.isCompleted ? '[x]' : '[ ]';
        buf.writeln('  $check ${s.title}');
      }
    }
    return buf.toString().trimRight();
  }
}
