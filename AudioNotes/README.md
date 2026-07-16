# AudioNotes

A voice-first Android task manager with AI-powered understanding. Tap the microphone, speak your task, and the app automatically extracts the title, due date, priority, and subtasks — all stored locally, no account required.

---

## Features

### Voice Task Creation
Tap the large microphone button at the bottom of the screen. Speak your task in **Russian** (default) or any language supported by your device's speech engine. The task appears instantly after speech ends — enriched by AI if an API key is configured.

### AI Task Understanding
Every new task (voice or manual) is parsed by `TaskUnderstandingService`. If an Anthropic API key is provided, the Claude Haiku model extracts:

| Input example | What the AI extracts |
|---|---|
| "Buy milk, eggs, cheese" | Title: "Buy" · Subtasks: Milk, Eggs, Cheese |
| "Go to the barber tomorrow at 10:00" | Title: "Go to the barber" · Due date: tomorrow 10:00 |
| "Срочно — позвонить клиенту" | Title: "Позвонить клиенту" · Priority: High |
| "Submit report by Friday" | Title: "Submit report" · Due date: coming Friday |

If no API key is configured, or if the AI call fails for any reason, the raw transcription becomes the task title — **the user never loses their voice note**.

### Extended Task Model
Each task now carries:
- `title` — concise action phrase
- `isCompleted` — toggle state
- `createdAt` — creation timestamp
- `dueDate` *(optional)* — deadline; shown in red if overdue, amber if today
- `priority` — None / Low / Medium / High, shown as a colored dot
- `subtasks` — list of sub-items, each independently toggleable

### Manual Task Creation
Tap the **+** button in the AppBar. A bottom sheet with a text field appears. Type your task and press **Add task** — the same AI understanding pipeline runs on the typed text.

### Edit Task
Each task row has an **edit icon**. Tap it to open a pre-filled dialog. Press **Save** to persist; **Cancel** to discard.

### Delete with Confirmation
Swipe left on a task to reveal the delete background. A confirmation dialog shows before the task is removed. Cancel restores the row in place.

### Complete / Uncomplete
Tap the circle checkbox on any task or subtask to toggle completion. Subtask completions persist independently of the parent task.

### Sorting
Tap the **sort icon** in the AppBar to choose from:
- Newest first (default)
- Oldest first
- By due date
- By priority (High → Low → None)
- A – Z

Selections are persisted with `SharedPreferences` and survive app restarts.

### Filtering
A scrollable chip bar below the AppBar provides instant filtering:
- All · Done · Active
- High priority · Medium · Low priority
- Today · Upcoming · No date

Sort and filter combine — e.g. "Upcoming" + "By due date" shows future tasks in chronological order.

---

## AI Architecture

### TaskUnderstandingService interface (domain layer)

```dart
// lib/features/tasks/domain/services/task_understanding_service.dart
abstract class TaskUnderstandingService {
  Future<TaskUnderstanding> understand(String text, DateTime now);
}
```

The domain layer never imports `http` or any AI SDK. The app delegates to whichever implementation is injected by Riverpod.

### Implementations (data layer)

| Class | When used | Behaviour |
|---|---|---|
| `ClaudeTaskUnderstandingService` | API key is set | Calls Claude Haiku via Anthropic Messages API, parses JSON response |
| `FallbackTaskUnderstandingService` | No API key | Returns raw text as the title, no enrichment |

### JSON response schema

```json
{
  "title": "Buy",
  "priority": "none | low | medium | high",
  "dueDate": null,
  "subtasks": [
    { "title": "Milk" },
    { "title": "Eggs" }
  ]
}
```

`ClaudeTaskUnderstandingService` falls back to the raw text if:
- The HTTP call fails or times out (10 s)
- The response cannot be parsed as valid JSON
- The extracted title is empty

### Configuring the API key

Pass it at build time via `--dart-define`:

```bash
flutter run --dart-define=ANTHROPIC_API_KEY=sk-ant-...
flutter build apk --release --dart-define=ANTHROPIC_API_KEY=sk-ant-...
```

The key is read via `String.fromEnvironment('ANTHROPIC_API_KEY')` in `AppConstants`. Without it, `ClaudeTaskUnderstandingService` is never instantiated.

---

## Database Migration

| Version | Change |
|---|---|
| 1 | `id, title, is_completed, created_at` |
| 2 | + `due_date INTEGER`, `priority TEXT DEFAULT 'none'`, `subtasks TEXT DEFAULT '[]'` |

Existing installations upgrade automatically on first launch via SQLite `ALTER TABLE`. Old tasks read back with `dueDate = null`, `priority = none`, `subtasks = []`.

---

## Russian Speech Recognition

The app is pre-configured to use `ru_RU` as the recognition locale. To change it, edit `lib/core/constants/app_constants.dart`:

```dart
static const String defaultLocale = 'ru_RU'; // change to e.g. 'en_US'
```

---

## Installation

### Install the pre-built APK
1. Enable **Unknown sources** on your Android device.
2. Copy `build/app/outputs/flutter-apk/app-debug.apk` to the device.
3. Open the file and follow the prompt.

### Build from source
Requirements: Flutter SDK ≥ 3.19, Android Studio, connected device or emulator (API 21+).

```bash
flutter pub get
flutter build apk --debug
# With AI features:
flutter build apk --debug --dart-define=ANTHROPIC_API_KEY=sk-ant-...
```

---

## Tech Stack

| Concern | Package |
|---|---|
| State | flutter_riverpod 2.6 |
| Storage | sqflite 2.3 |
| Voice | speech_to_text 7.4 |
| AI HTTP | http 1.2 |
| Preferences | shared_preferences 2.3 |
| IDs | uuid 4.5 |
| Animations | flutter_animate 4.5 |
| Fonts | google_fonts 6.2 (Inter) |

---

## Project Structure

```
lib/
├── core/
│   ├── constants/app_constants.dart    # dbVersion, anthropicApiKey, locale
│   ├── theme/app_theme.dart
│   └── utils/date_formatter.dart       # format() + formatDueDate()
│
├── features/tasks/
│   ├── domain/
│   │   ├── entities/
│   │   │   ├── task.dart               # id, title, isCompleted, createdAt, dueDate, priority, subtasks
│   │   │   ├── subtask.dart            # id, title, isCompleted
│   │   │   └── priority.dart          # enum TaskPriority { none, low, medium, high }
│   │   ├── repositories/task_repository.dart
│   │   ├── services/
│   │   │   └── task_understanding_service.dart   # abstract interface + value objects
│   │   └── usecases/
│   │
│   ├── data/
│   │   ├── models/task_model.dart      # SQLite ↔ entity; JSON subtasks encoding
│   │   ├── datasources/               # sqflite DAO with v1→v2 migration
│   │   ├── repositories/
│   │   └── services/
│   │       ├── claude_task_understanding_service.dart
│   │       └── fallback_task_understanding_service.dart
│   │
│   └── presentation/
│       ├── state/
│       │   ├── tasks_state.dart        # TaskSort, TaskFilter enums + displayedTasks getter
│       │   └── voice_input_state.dart
│       ├── notifiers/
│       ├── providers/providers.dart
│       ├── screens/tasks_screen.dart
│       └── widgets/
│           ├── sort_filter_bar.dart    # horizontal filter chip row
│           ├── task_list_item.dart     # priority dot, due date, subtask list
│           └── ...
│
├── app.dart
└── main.dart                           # async SharedPreferences init
```

---

## Adding Future AI Providers

To swap in a different AI backend (OpenAI, Gemini, local LLM):

1. Create `lib/features/tasks/data/services/your_service.dart` implementing `TaskUnderstandingService`
2. In `providers.dart`, return your service from `taskUnderstandingServiceProvider`

Zero changes to domain or presentation layers.

---

## Known Limitations

- No offline STT fallback — requires Google Speech Services
- Edit dialog only changes task title; due date / priority / subtasks require re-creation
- Android only
