# AudioNotes — Developer Guide

## Project overview

A voice-first Android task manager. Users tap a large microphone button, dictate a task, and it
appears instantly in their list. Data is stored locally with no account required; Google Calendar,
Drive backup, Notion and shared projects (Firestore) are optional.

Designed for extensibility: AI summarisation, cloud sync, reminders, and accounts can each be
added as new features without touching existing code.

---

## Architecture

Clean Architecture with a feature-based folder layout.

```
lib/
├── core/                          # Shared infrastructure (theme, constants, utils)
│   ├── constants/app_constants.dart
│   ├── design/                    # Tokens, springs, grouped cards, segments, tab bar
│   ├── theme/app_theme.dart       # Material 3 light + dark themes
│   └── utils/date_formatter.dart
│
├── features/
│   ├── ai_insights/ backup/ calendar/ notion_sync/ settings/ shared_projects/ tutorial/ welcome/
│   └── tasks/                     # The main feature; the others follow the same layout
│       ├── domain/                # Pure Dart — no Flutter, no packages
│       │   ├── entities/task.dart
│       │   ├── repositories/task_repository.dart   # Abstract interface
│       │   └── usecases/          # One class, one method, one responsibility
│       │
│       ├── data/                  # Implements domain contracts
│       │   ├── models/task_model.dart              # SQLite row ↔ entity
│       │   ├── datasources/task_local_datasource.dart  # sqflite DAO
│       │   └── repositories/task_repository_impl.dart
│       │
│       └── presentation/
│           ├── state/             # Plain Dart state classes (Equatable)
│           ├── notifiers/         # StateNotifier logic
│           ├── providers/providers.dart  # All Riverpod providers
│           ├── screens/tasks_screen.dart
│           └── widgets/           # Composable, single-responsibility widgets
│
├── app.dart                       # MaterialApp + theme + routes
└── main.dart                      # ProviderScope + runApp
```

### Dependency rule

`presentation` → `domain` ← `data`

The domain layer has zero external dependencies. Add new packages only in `data/` or
`presentation/`.

---

## Tech stack

| Layer | Package | Why |
|---|---|---|
| State | `flutter_riverpod ^2.6` | Compile-safe DI + reactive state; scales to async/family |
| Storage | `sqflite ^2.3` | Mature, no codegen, easy to migrate with version callbacks |
| Voice | `speech_to_text ^6.6` | Cross-platform; exposes partial results + sound level |
| IDs | `uuid ^4.5` | v4 random UUIDs, no server needed |
| Equality | `equatable ^2.0` | Value equality without codegen |
| Animation | `flutter_animate ^4.5` | Declarative, chainable animations |
| Fonts | `google_fonts ^6.2` | Inter typeface |
| Intl | `intl ^0.19` | Date formatting |
| Permissions | `permission_handler ^11.3` | Runtime mic permission on Android |

---

## Prerequisites

1. **Flutter SDK ≥ 3.19** — install from https://docs.flutter.dev/get-started/install/windows/android
2. **Android Studio** with Android SDK 34
3. **Physical Android device** or emulator with API 21+ (Android 5.0)
   - Speech recognition works on emulator but requires Google Play Services

---

## First-time setup

```bash
# 1. Install dependencies
flutter pub get

# 2. Verify device is connected
flutter devices

# 3. Run on device
flutter run

# 4. (Optional) Build release APK
flutter build apk --release
```

The app requires **microphone permission** at runtime. The first time you tap the mic button,
Android will show a system dialog. Deny = speech recognition won't work.

---

## Adding new features

### Add a new field to Task

1. `domain/entities/task.dart` — add the field + update `copyWith`, `props`
2. `data/models/task_model.dart` — add column to `createTableSQL`, `fromMap`, `toMap`
3. `data/datasources/task_local_datasource.dart` — bump `_dbVersion` and add migration in
   `onUpgrade`

### Add a new use case

1. Create `domain/usecases/your_usecase.dart`
2. Add a `Provider` in `presentation/providers/providers.dart`
3. Inject into the relevant `StateNotifier`

### Add AI transcription correction

Add a `TranscriptionService` abstraction in `domain/`, implement it with your chosen API in
`data/`, inject via Riverpod. The `VoiceInputNotifier` calls it before returning the final text.

### Add cloud sync

Implement `TaskRepository` as `TaskRemoteRepositoryImpl` in `data/`. Use a `CacheFirstRepository`
decorator that delegates reads to local and writes to both. Zero changes to domain or presentation.

### Add reminders

Add `reminder_at: DateTime?` to `Task`. Create `ReminderService` in `domain/`. Implement with
`flutter_local_notifications` in `data/`. Trigger from `TasksNotifier.addTask`.

---

## Running tests

```bash
# Unit tests
flutter test

# Widget tests
flutter test test/widget_test.dart

# Integration tests (requires connected device)
flutter test integration_test/
```

---

## Key provider graph

```
taskLocalDatasourceProvider
  └── taskRepositoryProvider
        ├── getTasksUseCaseProvider
        ├── addTaskUseCaseProvider
        ├── toggleTaskUseCaseProvider
        └── deleteTaskUseCaseProvider
              └── tasksProvider (StateNotifierProvider<TasksNotifier, TasksState>)

voiceInputProvider (autoDispose — lives only while overlay is open)
```

---

## Linting

`analysis_options.yaml` enforces strict lint rules. Run `flutter analyze` before committing.

---

## Minimum SDK

`minSdkVersion 21` (Android 5.0). Required by `speech_to_text` and `permission_handler`.

---

## Known limitations / future work

- No offline STT fallback — device relies on Google's on-device model when available
- `firestore.rules` and the shared projects code depend on each other: invitation ids are
  `<project id>_<SHA-256 of the email>`. Deploy the rules together with a release that needs them:
  `firebase deploy --only firestore:rules`
- Release signing uses key rotation, starting with 2.4.7: Android 13+ sees the new key, Android 12 and
  earlier the old debug keystore. The updater accepts a rotated key from 2.4.6 on; 2.4.5 and earlier
  reject it. CI signs with the `ANDROID_RELEASE_KEYSTORE_BASE64`, `ANDROID_RELEASE_KEYSTORE_PASSWORD`
  and `ANDROID_SIGNING_LINEAGE_BASE64` secrets. Never remove the old keystore: Android 12 and
  earlier still need it, and never go back to old-key-only APKs after a rotated release
