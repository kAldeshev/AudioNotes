import 'package:audio_notes/features/tasks/data/services/openai_task_understanding_service.dart';
import 'package:audio_notes/features/tasks/presentation/widgets/sync_status_indicator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 8, 12);

  SyncStatus? status({
    bool notion = true,
    bool notionSyncing = false,
    DateTime? notionAt,
    String? notionError,
    bool calendar = false,
    DateTime? calendarAt,
    String? calendarError,
    bool online = true,
    bool busy = false,
  }) =>
      SyncStatus.of(
        notionActive: notion,
        notionSyncing: notionSyncing,
        notionSyncedAt: notionAt,
        notionError: notionError,
        calendarActive: calendar,
        calendarSyncedAt: calendarAt,
        calendarError: calendarError,
        online: online,
        busy: busy,
      );

  group('SyncStatus.of', () {
    test('shows nothing when no service syncs', () {
      expect(status(notion: false), isNull);
    });

    test('offline wins over everything else', () {
      expect(
        status(online: false, notionError: 'x', busy: true)!.phase,
        SyncPhase.offline,
      );
    });

    test('syncing while Notion runs or a manual sync is busy', () {
      expect(status(notionSyncing: true)!.phase, SyncPhase.syncing);
      expect(
        status(notion: false, calendar: true, busy: true)!.phase,
        SyncPhase.syncing,
      );
    });

    test('collects errors of the connected services only', () {
      final s = status(
        notionError: 'token missing',
        calendar: true,
        calendarError: '403: denied',
      )!;
      expect(s.phase, SyncPhase.failed);
      expect(s.errors, [
        'Notion: token missing',
        'Google Calendar: 403: denied',
      ]);
      expect(
        status(calendarError: 'old error', notionAt: now)!.phase,
        SyncPhase.synced,
      );
    });

    test('synced time is the oldest of the services', () {
      final s = status(
        notionAt: now.subtract(const Duration(minutes: 2)),
        calendar: true,
        calendarAt: now.subtract(const Duration(minutes: 30)),
      )!;
      expect(s.phase, SyncPhase.synced);
      expect(s.label(now), 'Synced 30 min ago');
    });

    test('a service that never synced makes the time unknown', () {
      final s = status(notionAt: now, calendar: true)!;
      expect(s.label(now), 'Not synced yet');
    });

    test('labels', () {
      expect(status(notionAt: now)!.label(now), 'Synced just now');
      expect(
        status(notionAt: now.subtract(const Duration(hours: 3)))!.label(now),
        'Synced 3 h ago',
      );
      expect(
        status(notionAt: now.subtract(const Duration(days: 2)))!.label(now),
        'Synced 2 d ago',
      );
    });
  });

  group('extractJsonObject', () {
    test('strips code fences and text around the object', () {
      expect(
        extractJsonObject('Here you go:\n```json\n{"title": "a"}\n```'),
        '{"title": "a"}',
      );
    });

    test('keeps nested objects whole', () {
      expect(
        extractJsonObject('{"a": {"b": 1}} done'),
        '{"a": {"b": 1}}',
      );
    });

    test('returns the text when there is no object', () {
      expect(extractJsonObject('  nothing '), 'nothing');
    });
  });
}
