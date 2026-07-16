# AudioNotes

A voice-first Android task manager with AI-powered understanding. Tap the microphone, speak your task, and the app automatically extracts the title, due date, priority, and subtasks — all stored locally, no account required.

---

## Features

### Voice Task Creation
Tap the large **microphone button** (bottom right) and speak your task in **Russian** (default) or any language supported by your device's speech engine. The task appears instantly after speech ends — enriched by AI if an API key is configured.

### Manual Task Creation
Tap the **+ button** (bottom left). A bottom sheet with a text field appears — type anything in any language, including **Cyrillic/Russian**. Press **Add task** and the same AI understanding pipeline processes the text.

### AI Task Understanding
Every new task (voice or manual) is parsed by `TaskUnderstandingService`. If an OpenAI or Anthropic API key is provided, the model extracts:

| Input example | What the AI extracts |
|---|---|
| "Buy milk, eggs, cheese" | Title: "Buy" · Subtasks: Milk, Eggs, Cheese |
| "Go to the barber tomorrow at 10:00" | Title: "Go to the barber" · Due date: tomorrow 10:00 |
| "Срочно — позвонить клиенту" | Title: "Позвонить клиенту" · Priority: High |
| "Submit report by Friday" | Title: "Submit report" · Due date: coming Friday |

If no API key is configured, or if the AI call fails for any reason, the raw transcription becomes the task title — **the user never loses their voice note**.

### Extended Task Model
Each task carries:
- `title` — concise action phrase
- `isCompleted` — toggle state
- `dueDate` *(optional)* — deadline; shown in red if overdue, amber if today
- `priority` — None / Low / Medium / High, shown as a colored dot
- `subtasks` — list of sub-items, each independently toggleable

### Full Task Editing
Each task card has an **edit icon**. Tap it to open the edit sheet with:
- **Title** — multi-line text field (supports all languages including Cyrillic)
- **Priority** — segmented button: None / Low / Med / High
- **Due date** — calendar date picker with clear button
- **Due time** — time picker (available after picking a date) with clear button
- **Subtasks** — add, edit, delete, mark complete, reorder by drag handle
- Validation: title and subtask fields cannot be empty; whitespace is trimmed
- Save persists all changes immediately; Cancel discards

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

## Russian / Cyrillic Support

- **Voice**: pre-configured to `ru_RU` locale — speaks Russian to the mic button
- **Manual input**: the text field has no capitalization restriction, accepting Cyrillic characters from any Russian keyboard layout
- **Edit**: all text fields in the edit sheet support Cyrillic input
- **AI prompts**: the system prompt instructs the model to keep the original language, so Russian titles stay in Russian after AI processing

To change the voice locale, edit `lib/core/constants/app_constants.dart`:

```dart
static const String defaultLocale = 'ru_RU'; // change to e.g. 'en_US'
```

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
| `OpenAITaskUnderstandingService` | `OPENAI_API_KEY` is set | Calls `gpt-4o-mini` with `response_format: json_object`, parses JSON |
| `ClaudeTaskUnderstandingService` | `ANTHROPIC_API_KEY` is set | Calls `claude-haiku-4-5-20251001` via Anthropic Messages API, parses JSON |
| `FallbackTaskUnderstandingService` | No API key | Returns raw text as the title, no enrichment |

OpenAI takes priority over Anthropic if both keys are present.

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

All implementations fall back to the raw text if the HTTP call fails, times out (10 s), produces invalid JSON, or returns an empty title.

### Configuring the API key

Pass at build time via `--dart-define`:

```bash
# OpenAI (recommended)
flutter run --dart-define=OPENAI_API_KEY=sk-proj-...
flutter build apk --release --dart-define=OPENAI_API_KEY=sk-proj-...

# Anthropic
flutter run --dart-define=ANTHROPIC_API_KEY=sk-ant-...
```

The key is read via `String.fromEnvironment(...)` in `AppConstants`. It is baked into the APK at compile time and never stored in source files or git-tracked files.

---

## Database Migration

| Version | Change |
|---|---|
| 1 | `id, title, is_completed, created_at` |
| 2 | + `due_date INTEGER`, `priority TEXT DEFAULT 'none'`, `subtasks TEXT DEFAULT '[]'` |

Existing installations upgrade automatically on first launch via SQLite `ALTER TABLE`. Old tasks read back with `dueDate = null`, `priority = none`, `subtasks = []`.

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
flutter build apk --debug --dart-define=OPENAI_API_KEY=sk-proj-...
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
│   ├── constants/app_constants.dart    # dbVersion, openAiApiKey, anthropicApiKey, locale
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
│   │       ├── openai_task_understanding_service.dart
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
│           ├── edit_task_sheet.dart    # full edit sheet: title, priority, date/time, subtasks
│           ├── sort_filter_bar.dart    # horizontal filter chip row
│           ├── task_list_item.dart     # priority dot, due date, subtask list
│           └── ...
│
├── app.dart
└── main.dart                           # async SharedPreferences init
```

---

## Adding Future AI Providers

To swap in a different AI backend (Gemini, local LLM):

1. Create `lib/features/tasks/data/services/your_service.dart` implementing `TaskUnderstandingService`
2. In `providers.dart`, return your service from `taskUnderstandingServiceProvider`

Zero changes to domain or presentation layers.

---

## Known Limitations

- No offline STT fallback — requires Google Speech Services
- Android only
