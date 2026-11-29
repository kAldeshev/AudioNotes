# Android app updates

The Settings screen checks the latest published release in the public GitHub
repository [kAldeshev/AudioNotes-Releases](https://github.com/kAldeshev/AudioNotes-Releases).
Only release assets are public; the AudioNotes source repository can stay private.
The app downloads the APK and verifies its SHA-256 checksum before opening
Android's installer.

## One-time setup

1. Create a **public** GitHub repository named \`AudioNotes-Releases\` under
   the \`kAldeshev\` account. It should contain release assets only.
2. Build an APK whose package name and signing certificate match the app
   installed on the phone.
3. Calculate its SHA-256 checksum on Windows:
   \`Get-FileHash .\\build\\app\\outputs\\flutter-apk\\app-release.apk -Algorithm SHA256\`.
4. Create a GitHub release in \`AudioNotes-Releases\` and attach:
   - \`app-release.apk\`
   - \`update.json\`, with this content:

\`\`\`json
{
  "versionCode": 2,
  "versionName": "1.0.1",
  "packageName": "com.audionotes.audio_notes",
  "apkAsset": "app-release.apk",
  "sha256": "64-character-lowercase-sha256-of-the-apk",
  "releaseNotes": "What changed in this version."
}
\`\`\`

The \`packageName\` must match the app being updated. For the local development
variant use \`com.audionotes.audio_notes.dev\`. The release must be published,
not left as a draft, because the app checks the latest published release.

## Publishing later updates

1. Increment the build number in \`pubspec.yaml\`, for example
   \`version: 1.0.1+2\`.
2. Build the APK with \`flutter build apk --release\`.
3. Calculate the checksum and create a new GitHub release with the APK and
   matching \`update.json\`. Increase \`versionCode\` for every release.
4. Publish the release. The app will find it from Settings → App updates.

This project currently signs release APKs with the local debug keystore.
Build updates on the same PC and keep that keystore unchanged, or Android will
reject the update because its signing certificate does not match the installed
app. Android also requires the user to allow AudioNotes to install unknown
apps and confirm each installation.
