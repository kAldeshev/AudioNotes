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
- **Backup & Restore** — encrypted Google Drive backups with Replace/Merge restore strategies
- **Export** — share tasks as JSON, CSV, or PDF; import JSON/CSV files
- **AI Insights** — ask natural-language questions about your tasks; works with OpenAI, Anthropic, or offline mock
- **Shared Projects** — share any project with other registered users by email; real-time bi-directional sync via Firestore with full offline support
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

## AI Insights

Tap the sparkle icon (✨) in the AppBar to open the AI Insights chat. Ask questions about your tasks in plain language:

- "What tasks are due today?"
- "Do I have any overdue items?"
- "What are my high-priority tasks this week?"
- "Give me a summary of everything"

### Privacy

The AI only receives task titles, project names, priorities, categories, due dates, and completion status — never IDs, OAuth tokens, calendar sync state, or any app internals.

### Providers

| Provider | Model | How to enable |
|---|---|---|
| OpenAI (default) | `gpt-4o-mini` | `--dart-define=OPENAI_API_KEY=sk-...` |
| Anthropic | `claude-haiku-4-5-20251001` | `--dart-define=ANTHROPIC_API_KEY=sk-ant-...` |
| Mock (offline) | — | Select in Settings → AI Insights |

Switch provider, model, and API key override in **Settings → AI Insights**. Conversation history is saved locally (SQLite) and can be cleared at any time.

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

Live features using the cloud foundation:
- **Shared Projects** (v1.8.0) — collaborate on task lists in real time via Firestore

Planned future features:
- **Multi-device sync** — Firestore real-time sync across all personal devices
- **Push notifications** — FCM task reminders

---

## Shared Projects (v1.8.0)

Share any project with other registered Voice ToDo users. Both users work on the same project with real-time, bi-directional task synchronisation and full offline support.

### Features

| Feature | Detail |
|---|---|
| Share by email | Invite any registered user via their Google account email |
| Invitation flow | Recipient sees a badge + Invitations screen; can Accept or Decline |
| Real-time sync | Firestore snapshots push task changes to all members instantly |
| Offline support | Firestore offline persistence queues edits; syncs on reconnect |
| Ownership model | Only the owner can Share, remove members, or Stop Sharing |
| Shared badge | Group icon on shared projects in the project selector |
| Members screen | View all members, join dates, and remove individual members (owner only) |

### Firebase setup (required for Shared Projects)

1. Create a Firebase project at https://console.firebase.google.com
2. Add an **Android** app — package name: `com.audionotes.audio_notes`
3. Download `google-services.json` → place it at `android/app/google-services.json` (replaces the placeholder)
4. Enable **Cloud Firestore** (Native mode) in the Firebase Console
5. Enable **Authentication → Sign-in method → Google**
6. Deploy security rules:
   ```bash
   firebase deploy --only firestore:rules
   ```
7. Run `flutterfire configure` to regenerate `lib/firebase_options.dart` with real values

Without a real Firebase configuration the app compiles and runs normally — Shared Projects features are silently disabled.

### Security rules

See `firestore.rules` in the project root. Rules enforce:
- Users can only read and write their own `users/` document; `user_lookup/` tells whether an email
  is registered, by its SHA-256, and cannot be listed
- Joining a project takes a pending invitation from its owner
- Only project members can read/write tasks in `shared_projects/{pid}/tasks/`
- Only the project owner can delete the shared project document
- Invitations can only be created by the project owner; accepted/declined by owner or invitee

---

## Backup & Restore

AudioNotes can back up all tasks and projects to a dedicated `VoiceToDo/Backups` folder in the signed-in user's Google Drive.

### Features

| Feature | Detail |
|---|---|
| Automatic backup | Daily / Weekly / Monthly — triggered silently on app resume |
| Manual backup | "Backup Now" button in Settings → Backup & Restore |
| Encryption | AES-256-CBC with PBKDF2 key derivation; password never stored |
| Deduplication | SHA-256 hash check — skips upload if data is unchanged |
| Retention | Keeps the last 30 backups; older ones are deleted automatically |
| Restore strategies | **Replace** (full overwrite) or **Merge** (add newer, keep existing) |
| Calendar preservation | Merge restore preserves local `calendarEventId` when available |

### Export

From Settings → Backup & Restore → Export:

- **JSON** — full machine-readable export of all tasks and projects
- **CSV** — spreadsheet-compatible with columns: ID, Title, Completed, Priority, Category, Project, Due Date, Created At
- **PDF** — formatted report grouped by project, shareable via any app

### Import

Accepts `.json`, `.csv`, and `.gz` (encrypted or plain) backup files.  
A preview screen shows new/updated/skipped counts before any data is changed.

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
│   ├── backup/        # Backup, restore, export, and import (Drive + local files)
│   ├── ai_insights/   # AI chat — domain/data/presentation (OpenAI / Anthropic / mock)
│   ├── welcome/       # First-launch onboarding screen
│   └── settings/      # Account, theme, language, backup, AI, about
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
| Drive | `googleapis ^14` | Google Drive API v3 |
| Firebase Core | `firebase_core ^3.8` | Firebase initialisation |
| Firebase Auth | `firebase_auth ^5.3` | Firebase UID exchange for Shared Projects |
| Firestore | `cloud_firestore ^5.5` | Real-time task sync + invitations |
| Encryption | `encrypt ^5.0` | AES-256-CBC backup encryption |
| PDF | `pdf ^3.11` | PDF export |
| File picker | `file_picker ^8.1` | Import file selection |
| Share | `share_plus ^10.1` | Export sharing |
| Crypto | `crypto ^3.0` | SHA-256 checksums + PBKDF2 |

---

## Minimum SDK

`minSdkVersion 21` (Android 5.0)
