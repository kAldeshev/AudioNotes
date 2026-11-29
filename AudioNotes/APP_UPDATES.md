# Android app updates

The Settings screen checks the latest published release in the public GitHub
repository [kAldeshev/AudioNotes-Releases](https://github.com/kAldeshev/AudioNotes-Releases).
Only release assets are public; the AudioNotes source repository can stay private.
The app downloads the APK and verifies its SHA-256 checksum before opening
Android's installer.

## One-time setup

The workflow in `.github/workflows/android-release.yml` builds and publishes
updates when a version tag is pushed to the private AudioNotes repository.

1. In **AudioNotes → Settings → Secrets and variables → Actions**, add:
   - `ANDROID_DEBUG_KEYSTORE_BASE64`: base64 contents of the debug keystore
     already used to sign the app on your phone. On Windows, run this locally
     and copy its output directly into the GitHub secret:
     `[Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\.android\debug.keystore"))`
   - `RELEASES_REPO_TOKEN`: a fine-grained GitHub token restricted to
     `kAldeshev/AudioNotes-Releases` with **Contents: Read and write**.
2. Keep the keystore secret private. Do not paste its value into chat or commit
   the keystore file to either repository.
3. Confirm that `AudioNotes-Releases` is public.

The signing key must stay the same as the one used by the app already installed
on the phone. The workflow installs that key on its temporary runner before
building. Without it, Android will reject an update as signed by a different
certificate.

## Publishing updates

1. Increase the version and build number in `pubspec.yaml`, for example
   `version: 1.0.1+2`.
2. Commit and push the change to `master`.
3. Create and push a matching tag. For version `1.0.1`, run:
   `git tag v1.0.1`
   `git push origin v1.0.1`
4. GitHub Actions builds the signed APK, calculates its SHA-256 checksum,
   creates `update.json`, and publishes both files as a release in
   `AudioNotes-Releases`.

The package name is read from `android/app/build.gradle`. It must match the
installed app; the standard package is `com.audionotes.audio_notes`. If the
phone has a separately installed development variant, that variant must be
built and published with its own matching package name.

Android still requires the user to allow installs from AudioNotes and confirm
each installation. Standard GitHub-hosted runners in public repositories are
free; private repository runs use the included Actions allowance for the
account plan.
