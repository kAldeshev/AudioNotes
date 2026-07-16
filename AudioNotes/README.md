# AudioNotes

A voice-first Android task manager. Tap the microphone, speak, and your task appears instantly. All data is stored locally — no account required.

---

## Features

### Voice Task Creation
Tap the large microphone button at the bottom of the screen. Speak your task in **Russian** (default) or any language supported by your device's speech engine. The transcribed text appears in real time; the task is saved automatically when speech ends.

### Manual Task Creation
Tap the **+** button in the top-right corner of the screen. A bottom sheet opens with a text field that auto-focuses and opens the keyboard. Type your task and press **Add task** or hit Enter. Empty input is rejected. The task appears at the top of the list immediately.

### Edit Task
Each task row has an **edit icon** (pencil). Tap it to open a pre-filled dialog. Edit the title, then press **Save** — the list updates instantly and the change is persisted to the database. Press **Cancel** to discard changes.

### Delete Task with Confirmation
Swipe a task row to the **left**. A red background with a trash icon appears. A confirmation dialog ("Delete task?") shows the task title. Tap **Delete** to remove it, or **Cancel** to restore the row in place.

### Complete / Uncomplete Task
Tap anywhere on the task row (or on the circle checkbox) to toggle completion. Completed tasks show a strikethrough and a checkmark icon.

### Persistent Storage
All tasks survive app restarts. SQLite stores id, title, isCompleted, and createdAt.

---

## Russian Speech Recognition

The app is pre-configured to use `ru_RU` as the recognition locale. This is passed directly to the device's on-device speech engine (Google Speech Services on Android), which supports Russian out of the box. No additional configuration is needed.

To change the language, edit `lib/core/constants/app_constants.dart`:

```dart
static const String defaultLocale = 'ru_RU'; // change to e.g. 'en_US'
```

---

## Installation

### Install the pre-built APK (easiest)

1. Enable **Unknown sources** on your Android device (Settings → Security or Apps → Special app access → Install unknown apps).
2. Copy `build/app/outputs/flutter-apk/app-debug.apk` to your device.
3. Open the file from the device's file manager and follow the installation prompt.

### Build from source

Requirements: Flutter SDK ≥ 3.19, Android Studio, connected device or emulator (API 21+).

```bash
flutter pub get
flutter build apk --debug   # debug build, no signing needed
# APK is at: build/app/outputs/flutter-apk/app-debug.apk
```

---

## Tech Stack

| Concern | Package |
|---|---|
| State | flutter_riverpod 2.6 |
| Storage | sqflite 2.3 |
| Voice | speech_to_text 7.4 |
| IDs | uuid 4.5 |
| Animations | flutter_animate 4.5 |
| Fonts | google_fonts 6.2 (Inter) |

---

## Project Structure

```
lib/
├── core/                    # Theme, constants, utilities
├── features/tasks/
│   ├── domain/              # Pure Dart — entities, repository interface, use cases
│   ├── data/                # SQLite datasource + repository implementation
│   └── presentation/        # Riverpod notifiers, providers, screens, widgets
├── app.dart
└── main.dart
```

---

## Known Limitations

- No offline STT fallback — requires Google Speech Services
- No task categories or reminders (planned)
- Android only
