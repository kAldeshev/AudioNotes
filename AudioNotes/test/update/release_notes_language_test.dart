import 'package:audio_notes/core/update/app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final apkUrl =
      Uri.parse('https://github.com/a/b/releases/download/v1/app.apk');
  Map<String, dynamic> map({Object? en}) => {
        'versionCode': 2,
        'versionName': '2.0.0',
        'packageName': 'p',
        'apkAsset': 'app-release.apk',
        'sha256': 'a' * 64,
        'releaseNotes': 'Русский',
        if (en != null) 'releaseNotesEn': en,
      };

  test('notes follow the app language', () {
    final update =
        AppUpdateManifest.fromMap(map(en: 'English'), apkUrl: apkUrl);
    expect(update.notes(russian: true), 'Русский');
    expect(update.notes(russian: false), 'English');
  });

  test('older manifests without English notes fall back to Russian', () {
    final update = AppUpdateManifest.fromMap(map(), apkUrl: apkUrl);
    expect(update.notes(russian: false), 'Русский');
  });
}
