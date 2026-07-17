# AudioNotes

A voice-first Android task manager. Dictate tasks, organise by project, and let AI understand due dates, priorities, and categories — all stored locally, no account required.

---

## Features

- **Voice task creation** — tap the mic, speak, and the task appears instantly
- **AI understanding** — extracts due dates, priorities, categories, and project names from natural speech
- **Projects** — organise tasks by area (Work, Home, etc.) with a permanent Inbox default
- **Reminders** — local notifications with exact alarm support
- **Edit & delete** — full task editing with subtasks, due dates, and priority
- **Offline-first** — all data stored locally in SQLite; no account required
- **Google Sign-In** — optional authentication foundation for future cloud features
- **Theme** — System / Light / Dark with persistence
- **Language** — preference stored; full localisation in a future release

---

## Setup

### Prerequisites

- Flutter SDK ≥ 3.19
- Android Studio with Android SDK 34
- Android device or emulator (API 21+)

### Install & run

```bash
flutter pub get
flutter devices
flutter run
```

### Run with AI task understanding

```bash
# OpenAI
flutter run --dart-define=OPENAI_API_KEY=sk-...

# Anthropic Claude
flutter run --dart-define=ANTHROPIC_API_KEY=sk-ant-...
```

> **Security:** API keys are passed at build time only and never stored in source files or git-tracked files.

---

## Google Authentication

AudioNotes supports Google Sign-In as the foundation for future cloud features (Calendar, Drive backup, shared projects). Sign-in is optional — users can continue fully offline.

### Setting up OAuth credentials (Android)

1. Open [Google Cloud Console](https://console.cloud.google.com/) and create or select a project.

2. Enable the **Google Sign-In** API (or People API).

3. Go to **APIs & Services → Credentials → Create Credentials → OAuth 2.0 Client ID**.

4. Select **Android** as the application type.

5. Enter:
   - **Package name:** `com.audionotes.audio_notes`
   - **SHA-1 fingerprint** (debug):
     ```bash
     keytool -list -v \
       -keystore ~/.android/debug.keystore \
       -alias androiddebugkey \
       -storepass android \
       -keypass android
     ```

6. Save the credential. No `google-services.json` file is needed — `google_sign_in` uses the registered package name + SHA-1 directly.

7. For release builds, repeat step 5 with the release keystore SHA-1.

### iOS setup (future)

Add `REVERSED_CLIENT_ID` from `GoogleService-Info.plist` to the URL schemes in `ios/Runner/Info.plist`. See the [google_sign_in iOS setup guide](https://pub.dev/packages/google_sign_in).

---

## Authentication flow

```
App launch
  │
  ├── first launch (no onboarding flag)?
  │     └── WelcomeScreen
  │           ├── "Continue with Google" → Google OAuth → TasksScreen
  │           └── "Continue Offline"     → Offline mode → TasksScreen
  │
  └── returning user?
        ├── offline flag set → TasksScreen (offline mode)
        ├── previously signed in → silent sign-in attempt
        │     ├── success → TasksScreen (authenticated)
        │     └── failure → TasksScreen (unauthenticated, sign in via Settings)
        └── sign out → stays in TasksScreen, status = offline
```

---

## Offline mode

- Full task management works without an account
- Local SQLite storage only
- Settings screen shows "Offline Mode" with a Sign in button
- Switch to Google Sign-In anytime without reinstalling

---

## Cloud architecture (foundation)

The following abstractions are in place for future cloud features:

| Abstraction | Location | Purpose |
|---|---|---|
| `AuthenticationService` | `core/auth/domain/services/` | Raw OAuth operations |
| `AuthenticationRepository` | `core/auth/domain/repositories/` | Auth + user caching |
| `UserRepository` | `core/auth/domain/repositories/` | Local user profile storage |
| `CloudRepository` | `core/cloud/domain/repositories/` | Future: sync, backup, sharing |

Planned future features:
- **Google Calendar integration** — voice tasks with due dates sync to Calendar
- **Google Drive backup** — encrypted local DB backup
- **Shared projects** — collaborate on task lists via Google account
- **Multi-device sync** — Firestore real-time sync
- **Push notifications** — FCM task reminders

---

## Architecture

Clean Architecture with feature-based folders.

```
lib/
├── core/
│   ├── auth/          # Google auth + user profile (domain + data + presentation)
│   ├── cloud/         # Cloud repository abstraction (stub only in v1.3)
│   ├── constants/     # AppConstants
│   ├── theme/         # Material 3 light + dark themes
│   └── utils/
│
├── features/
│   ├── tasks/         # Voice + manual task management (domain → data → presentation)
│   ├── welcome/       # First-launch onboarding screen
│   └── settings/      # Account, theme, language, about
│
├── app.dart           # MaterialApp + reactive routing
└── main.dart          # Initialisation (timezone, notifications, prefs)
```

Dependency rule: `presentation` → `domain` ← `data`

---

## Tech stack

| Layer | Package | Purpose |
|---|---|---|
| State | `flutter_riverpod ^2.6` | DI + reactive state |
| Storage | `sqflite ^2.3` | Local task/project database |
| Secure storage | `flutter_secure_storage ^9.2` | OAuth token storage |
| Auth | `google_sign_in ^6.2` | Google OAuth 2.0 |
| Voice | `speech_to_text ^7.0` | Microphone input |
| Notifications | `flutter_local_notifications ^18` | Reminders |
| Preferences | `shared_preferences ^2.3` | Settings persistence |
| App info | `package_info_plus ^8.3` | Version string |
| Animations | `flutter_animate ^4.5` | Declarative animations |

---

## Minimum SDK

`minSdkVersion 21` (Android 5.0)
