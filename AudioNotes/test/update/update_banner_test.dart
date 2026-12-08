import 'package:audio_notes/core/constants/app_constants.dart';
import 'package:audio_notes/core/update/app_update_service.dart';
import 'package:audio_notes/core/update/update_reminder.dart';
import 'package:audio_notes/features/tasks/presentation/widgets/update_banner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppUpdateManifest _manifest(int code) => AppUpdateManifest(
      versionCode: code,
      versionName: '2.$code.0',
      packageName: 'com.audionotes.audio_notes',
      apkAsset: 'app-release.apk',
      apkUrl: Uri.parse('https://example.com/app.apk'),
      sha256: 'a' * 64,
      releaseNotes: '',
    );

void main() {
  final now = DateTime(2026, 12, 8, 10);

  group('UpdateReminder', () {
    test('shows a version never dismissed', () {
      expect(UpdateReminder.shouldShow(versionCode: 17, now: now), isTrue);
    });

    test('a dismissed version waits a week', () {
      bool show(Duration since) => UpdateReminder.shouldShow(
            versionCode: 17,
            now: now,
            dismissedVersion: 17,
            dismissedAt: now.subtract(since),
          );
      expect(show(Duration.zero), isFalse);
      expect(show(const Duration(days: 6, hours: 23)), isFalse);
      expect(show(const Duration(days: 7)), isTrue);
      expect(show(const Duration(days: 15)), isTrue);
    });

    test('a newer version shows at once', () {
      expect(
        UpdateReminder.shouldShow(
          versionCode: 18,
          now: now,
          dismissedVersion: 17,
          dismissedAt: now,
        ),
        isTrue,
      );
    });
  });

  group('AvailableUpdateNotifier', () {
    Future<AvailableUpdateNotifier> create(
      Future<AppUpdateManifest?> Function() check, {
      Map<String, Object> prefs = const {},
      DateTime? at,
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      final p = await SharedPreferences.getInstance();
      final n = AvailableUpdateNotifier(p, check, now: () => at ?? now);
      await Future<void>.delayed(Duration.zero);
      return n;
    }

    test('offers an available update', () async {
      final n = await create(() async => _manifest(17));
      expect(n.state?.versionCode, 17);
    });

    test('stays quiet when the check fails or finds nothing', () async {
      expect((await create(() async => null)).state, isNull);
      expect(
        (await create(() async => throw Exception('offline'))).state,
        isNull,
      );
    });

    test('dismissing remembers the version for a week', () async {
      final n = await create(() async => _manifest(17));
      await n.dismiss();
      expect(n.state, isNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(AppConstants.updateDismissedVersionKey), 17);
      final stored = {
        AppConstants.updateDismissedVersionKey: 17,
        AppConstants.updateDismissedAtKey:
            prefs.getString(AppConstants.updateDismissedAtKey)!,
      };

      final nextLaunch = await create(
        () async => _manifest(17),
        prefs: stored,
        at: now.add(const Duration(days: 1)),
      );
      expect(nextLaunch.state, isNull);

      final weekLater = await create(
        () async => _manifest(17),
        prefs: stored,
        at: now.add(const Duration(days: 7)),
      );
      expect(weekLater.state?.versionCode, 17);
    });
  });
}
