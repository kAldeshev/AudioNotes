import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../features/tasks/domain/entities/task.dart';
import 'calendar_event_mapper.dart';

/// Methods throw when Google cannot be reached or refuses the request.
class GoogleCalendarApiService {
  final GoogleSignIn _googleSignIn;

  GoogleCalendarApiService(this._googleSignIn);

  Future<CalendarApi> _getApi() async {
    if (_googleSignIn.currentUser == null) {
      await _googleSignIn.signInSilently();
    }
    final client = await _googleSignIn.authenticatedClient();
    if (client == null) throw Exception('Sign in to Google first');
    return CalendarApi(client);
  }

  bool _isGone(DetailedApiRequestError e) => e.status == 404 || e.status == 410;

  Future<String> ensureVoiceToDoCalendar() async {
    final prefs = await SharedPreferences.getInstance();
    final api = await _getApi();

    final cached = prefs.getString(AppConstants.voiceToDoCalendarIdKey);
    if (cached != null) {
      try {
        await api.calendarList.get(cached);
        return cached;
      } on DetailedApiRequestError catch (e) {
        // Deleted, or left over from another account.
        if (!_isGone(e)) rethrow;
        await prefs.remove(AppConstants.voiceToDoCalendarIdKey);
      }
    }

    final list = await api.calendarList.list(maxResults: 250);
    final id = (list.items ?? [])
            .where((c) => c.summary == AppConstants.voiceToDoCalendarName)
            .map((c) => c.id)
            .firstOrNull ??
        (await api.calendars.insert(
          Calendar()..summary = AppConstants.voiceToDoCalendarName,
        ))
            .id!;
    await prefs.setString(AppConstants.voiceToDoCalendarIdKey, id);
    return id;
  }

  /// Creates or updates the event of [task] and returns its id.
  Future<String> saveEvent(String calendarId, Task task) async {
    final api = await _getApi();
    final zone = await FlutterTimezone.getLocalTimezone();
    final ownId = calendarEventIdFor(task.id);

    Future<String> replace(String eventId) async {
      final event = await api.events.get(calendarId, eventId);
      applyTaskToEvent(event, task, zone);
      await api.events.update(event, calendarId, eventId);
      return eventId;
    }

    final linked = task.calendarEventId;
    if (linked != null) {
      try {
        return await replace(linked);
      } on DetailedApiRequestError catch (e) {
        if (!_isGone(e)) rethrow;
      }
    }

    final event = Event()..id = ownId;
    applyTaskToEvent(event, task, zone);
    try {
      await api.events.insert(event, calendarId);
      return ownId;
    } on DetailedApiRequestError catch (e) {
      if (e.status != 409) rethrow;
      return replace(ownId);
    }
  }

  Future<void> deleteEvent(String calendarId, String eventId) async {
    final api = await _getApi();
    try {
      await api.events.delete(calendarId, eventId);
    } on DetailedApiRequestError catch (e) {
      if (!_isGone(e)) rethrow;
    }
  }

  Future<List<Event>> fetchAppEvents(
    String calendarId, {
    DateTime? updatedMin,
  }) async {
    final api = await _getApi();
    final events = <Event>[];
    String? pageToken;
    do {
      final Events result;
      try {
        result = await api.events.list(
          calendarId,
          privateExtendedProperty: [
            'application=${AppConstants.calendarAppTag}',
          ],
          showDeleted: true,
          singleEvents: false,
          updatedMin: updatedMin?.toUtc(),
          maxResults: 500,
          pageToken: pageToken,
        );
      } on DetailedApiRequestError catch (e) {
        // Google forgets changes made too long ago: read everything.
        if (e.status != 410 || updatedMin == null) rethrow;
        return fetchAppEvents(calendarId);
      }
      events.addAll(result.items ?? const []);
      pageToken = result.nextPageToken;
    } while (pageToken != null);
    return events;
  }
}
