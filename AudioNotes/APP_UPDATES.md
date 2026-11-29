# Android app updates

The Settings screen checks the Firestore document `app_updates/android`.
The APK is downloaded from a public Google Drive file. Anyone with the Drive
link can download the APK. The app checks its SHA-256 checksum before opening
Android's installer.

## Setup

1. Build an APK whose package name and signing certificate match the app
   installed on the phone.
2. Upload the APK to Google Drive.
3. Set the APK's general access to **Anyone with the link — Viewer**.
4. Copy the file ID from its link. For a link like
   `https://drive.google.com/file/d/FILE_ID/view`, the ID is `FILE_ID`.
5. Calculate the APK checksum on Windows:
   `Get-FileHash .\build\app\outputs\flutter-apk\app-release.apk -Algorithm SHA256`.
6. Deploy the Firestore rules:
   `firebase deploy --only firestore:rules`.
7. In Firestore, create or update `app_updates/android` with:

```json
{
  "versionCode": 2,
  "versionName": "1.0.1",
  "packageName": "com.audionotes.audio_notes",
  "driveFileId": "FILE_ID",
  "sha256": "64-character-lowercase-sha256-of-the-apk",
  "releaseNotes": "What changed in this version."
}
```

The `packageName` must match the app being updated. The local development
copy may use `com.audionotes.audio_notes.dev`; use that value for APKs built
from that local variant.

## Publishing later updates

1. Increment the build number in `pubspec.yaml`, for example
   `version: 1.0.1+2`.
2. Build the APK with `flutter build apk --release`.
3. Upload it to Drive, enable link access, and copy its new file ID.
4. Update `app_updates/android` with the new build number, file ID, checksum,
   and release notes.

This project currently signs release APKs with the local debug keystore.
Build updates on the same PC and keep that keystore unchanged, or Android will
reject the update because its signing certificate does not match the installed
app. Android also requires the user to allow AudioNotes to install unknown
apps and confirm each installation.
