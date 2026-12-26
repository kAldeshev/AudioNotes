import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';

/// Help for users: every feature, how to set up Google and Notion, and what
/// each error means. The text lives here in both languages rather than in the
/// string table, because it is long prose, not interface labels.
class FaqScreen extends StatefulWidget {
  const FaqScreen({super.key});

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ru = L10n.isRussian;
    String pick(Bi text) => ru ? text.ru : text.en;
    final query = _search.text.trim().toLowerCase();
    bool matches(String text) => text.toLowerCase().contains(query);
    final sections = [
      for (final s in faqSections)
        (
          title: pick(s.title),
          items: [
            for (final i in s.items)
              if (query.isEmpty || matches(pick(i.q)) || matches(pick(i.a)))
                (q: pick(i.q), a: pick(i.a)),
          ],
        ),
    ].where((s) => s.items.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(title: Text(tr('Help & FAQ'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: tr('Search help'),
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          if (sections.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                tr('Nothing found'),
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          for (final s in sections) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
              child: Text(
                s.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final i in s.items)
              ExpansionTile(
                initiallyExpanded: query.isNotEmpty,
                title: Text(i.q, style: theme.textTheme.bodyLarge),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                shape: const Border(),
                collapsedShape: const Border(),
                children: [
                  SelectableText(
                    i.a,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.45,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

typedef Bi = ({String en, String ru});
typedef FaqItem = ({Bi q, Bi a});
typedef FaqSection = ({Bi title, List<FaqItem> items});

Bi _b(String en, String ru) => (en: en, ru: ru);
FaqItem _qa(Bi q, Bi a) => (q: q, a: a);

final List<FaqSection> faqSections = [
  (
    title: _b('Adding tasks', 'Добавление задач'),
    items: [
      _qa(
        _b('How do I add a task by voice?', 'Как добавить задачу голосом?'),
        _b(
          '1. Tap the large microphone button at the bottom.\n'
              '2. Say the task, for example "Call Anna tomorrow at 10, urgent".\n'
              '3. Short pauses do not stop the recording; it stops by itself after one minute.\n'
              '4. Tap Stop, check the text, then tap Add Task.\n\n'
              'The first time, Android asks for microphone access: allow it, or voice input will not work.\n'
              'Open "What to say" in the recording window to see the words for due date, reminder, priority, status, project, category, repeat and subtasks. They work once an AI key is added (see "Voice understanding").',
          '1. Нажмите большую кнопку микрофона внизу.\n'
              '2. Скажите задачу, например «Позвонить Анне завтра в 10, срочно».\n'
              '3. Короткие паузы запись не прерывают; через минуту она останавливается сама.\n'
              '4. Нажмите «Стоп», проверьте текст и нажмите «Добавить задачу».\n\n'
              'В первый раз Android спросит доступ к микрофону — разрешите, иначе голосовой ввод работать не будет.\n'
              'В окне записи откройте «Что сказать»: там слова для срока, напоминания, приоритета, статуса, проекта, категории, повтора и подзадач. Они работают, когда добавлен ключ ИИ (см. «Понимание голоса»).',
        ),
      ),
      _qa(
        _b('Russian and English recognition',
            'Распознавание русского и английского'),
        _b(
          'Settings → Ways to add tasks → Recognition language.\n\n'
              '• Automatic: recognition starts with the app language. Some phones with Android 14 or newer also switch between Russian and English while you speak; if yours does not, choose the language you dictate in.\n'
              '• Russian or English: only that language is recognized.\n\n'
              'If English is recognized poorly on an older phone, pick English here before dictating.',
          'Настройки → Способы добавления задач → Язык распознавания.\n\n'
              '• «Автоматически» — распознавание начинается с языка приложения. Некоторые телефоны с Android 14 и новее сами переключаются между русским и английским; если ваш не переключается, выберите язык, на котором диктуете.\n'
              '• «Русский» или «English» — распознаётся только этот язык.\n\n'
              'Если на старом телефоне английский распознаётся плохо, выберите здесь English перед диктовкой.',
        ),
      ),
      _qa(
        _b('Typing a task: the form and one line',
            'Ввод текстом: форма и одна строка'),
        _b(
          '• The "+" button opens the full form: title, description, project, status, priority, due date, category, reminder, repeat and subtasks. Tap Done at the top to save.\n'
              '• The one-line button: write everything in one sentence, for example "Pay rent on the 5th, high priority", and tap Add task. The date, priority and project are filled in for you (best with an AI key).\n\n'
              'Choose which buttons are shown in Settings → Ways to add tasks. At least one stays on.',
          '• Кнопка «+» открывает полную форму: название, описание, проект, статус, приоритет, срок, категория, напоминание, повтор и подзадачи. Сохраните кнопкой «Готово» вверху.\n'
              '• Кнопка «одной строкой»: напишите всё одним предложением, например «Оплатить аренду 5-го, высокий приоритет», и нажмите «Добавить задачу». Дата, приоритет и проект заполнятся сами (лучше всего с ключом ИИ).\n\n'
              'Какие кнопки показывать, выбирается в «Настройки → Способы добавления задач». Хотя бы одна остаётся включённой.',
        ),
      ),
      _qa(
        _b('The text I dictated disappeared', 'Надиктованный текст пропал'),
        _b(
          'The recording window no longer closes by swiping down, so text is not lost by accident. Close it only with Cancel.\n'
              'If the window shows an error, check the internet connection and that the Google app (speech services) is installed and up to date.',
          'Окно записи больше не закрывается свайпом вниз, поэтому текст случайно не теряется. Закрывайте его только кнопкой «Отмена».\n'
              'Если в окне появилась ошибка, проверьте интернет и что приложение Google (распознавание речи) установлено и обновлено.',
        ),
      ),
    ],
  ),
  (
    title: _b('Working with tasks', 'Работа с задачами'),
    items: [
      _qa(
        _b('Complete, edit, delete', 'Выполнить, изменить, удалить'),
        _b(
          '• Tap the circle on the left to complete a task, tap it again to reopen it.\n'
              '• Tap the card to show or hide its subtasks.\n'
              '• Tap the pencil to edit the task.\n'
              '• Swipe the card to the left to delete it.',
          '• Нажмите кружок слева, чтобы отметить задачу выполненной; ещё раз — чтобы вернуть.\n'
              '• Нажмите на карточку, чтобы показать или скрыть подзадачи.\n'
              '• Нажмите карандаш, чтобы изменить задачу.\n'
              '• Смахните карточку влево, чтобы удалить её.',
        ),
      ),
      _qa(
        _b('Changing several tasks at once', 'Изменить несколько задач сразу'),
        _b(
          'Press and hold a task to select it, then tap the others. At the top you can Select all, Set status or Delete. Tap the cross to cancel selection.',
          'Нажмите и удерживайте задачу, чтобы выбрать её, затем нажимайте на другие. Вверху появятся «Выбрать все», «Задать статус» и «Удалить». Крестик отменяет выбор.',
        ),
      ),
      _qa(
        _b('Subtasks, repeat, categories', 'Подзадачи, повтор, категории'),
        _b(
          'Open the task with the pencil. Tap Add next to Subtasks: a new subtask appears at the top of the list (to add at the end, turn off Settings → Ways to add tasks → New subtasks on top); Repeat sets a schedule (every day, on weekdays, weekly and so on); Category and Priority color the tags on the card.',
          'Откройте задачу карандашом. Нажмите «Добавить» у «Подзадач»: новая появится вверху списка (чтобы добавлять в конец, выключите «Настройки → Способы добавления задач → Новые подзадачи сверху»); «Повтор» задаёт расписание (каждый день, по будням, раз в неделю и т. д.); «Категория» и «Приоритет» окрашивают метки на карточке.',
        ),
      ),
      _qa(
        _b('Reminders', 'Напоминания'),
        _b(
          'Set a reminder in the task form. Android must allow AudioNotes to show notifications.\n\n'
              'Settings → Reminders → Repeat high-priority reminders: a reminder of a high-priority task repeats until you tap Done on it or complete the task. Choose how often and how many times.\n\n'
              'If reminders do not arrive: in Android settings allow notifications for AudioNotes, allow "Alarms & reminders", and turn off battery optimization for the app.',
          'Напоминание задаётся в форме задачи. Android должен разрешать AudioNotes показывать уведомления.\n\n'
              '«Настройки → Напоминания → Повторять напоминания важных задач»: напоминание задачи с высоким приоритетом повторяется, пока вы не нажмёте «Готово» в нём или не выполните задачу. Можно выбрать интервал и число повторов.\n\n'
              'Если напоминания не приходят: в настройках Android разрешите уведомления для AudioNotes, разрешите «Будильники и напоминания» и отключите для приложения оптимизацию батареи.',
        ),
      ),
    ],
  ),
  (
    title: _b('Finding tasks', 'Поиск задач'),
    items: [
      _qa(
        _b('The week strip', 'Строка дней недели'),
        _b(
          'Tap a day to see only the tasks due that day; tap it again to see everything. Swipe the strip sideways for other weeks. A dot under a day means it has open tasks.\n'
              'The first day of the week (Monday or Sunday) is set in Settings → Appearance; it also applies to the calendar.',
          'Нажмите день, чтобы увидеть только задачи со сроком в этот день; нажмите ещё раз — снова все. Смахните строку вбок, чтобы перейти к другим неделям. Точка под днём — на него есть невыполненные задачи.\n'
              'Первый день недели (понедельник или воскресенье) задаётся в «Настройки → Оформление» и действует и в календаре.',
        ),
      ),
      _qa(
        _b('Search, filters and sorting', 'Поиск, фильтры и сортировка'),
        _b(
          '• Search finds tasks by title and description.\n'
              '• Filters: Priority, Status and Due. Each can have several values at once; Clear resets them.\n'
              '• The sort button at the end of the filter row orders tasks by date, priority, title or when they were added. "Manual" lets you drag tasks by the handle.',
          '• Поиск ищет по названию и описанию.\n'
              '• Фильтры: «Приоритет», «Статус» и «Срок». В каждом можно выбрать несколько значений; «Очистить» сбрасывает их.\n'
              '• Кнопка сортировки в конце строки фильтров упорядочивает задачи по дате, приоритету, названию или времени добавления. «Вручную» — перетаскивание за ручку.',
        ),
      ),
      _qa(
        _b('Calendar view', 'Календарь'),
        _b(
          'Open the Calendar tab at the bottom to see tasks day by day for the whole month.',
          'Откройте вкладку «Календарь» внизу, чтобы увидеть задачи по дням за весь месяц.',
        ),
      ),
    ],
  ),
  (
    title: _b('Projects and sharing', 'Проекты и совместная работа'),
    items: [
      _qa(
        _b('Projects', 'Проекты'),
        _b(
          'Tap the project name at the top to switch projects. New creates a project. The ⋮ button next to a project renames, shares or deletes it; tasks of a deleted project move to Inbox.',
          'Нажмите на название проекта вверху, чтобы переключиться. «Новый» создаёт проект. Кнопка ⋮ рядом с проектом переименовывает его, открывает общий доступ или удаляет; задачи удалённого проекта переходят во «Входящие».',
        ),
      ),
      _qa(
        _b('Sharing a project', 'Общий доступ к проекту'),
        _b(
          '1. Sign in with Google (Settings → Account).\n'
              '2. Open the project list, tap ⋮ next to the project → Share.\n'
              '3. Enter the person\'s Google email and tap Send invite.\n'
              '4. They sign in to AudioNotes with that email and open Invitations (the envelope in the project list; a dot on the arrow next to the project name means there is one).\n\n'
              'Members are managed in ⋮ → Members. Stop Sharing removes everyone; your tasks stay on your phone.\n\n'
              'Errors:\n'
              '• "This person is already a member of the project" — nothing to do.\n'
              '• "An invitation has already been sent to this address" — ask them to open Invitations.\n'
              '• "You must be signed in to accept invitations" — sign in with Google first.\n'
              '• "Failed to accept invitation" — check the internet and try again.',
          '1. Войдите через Google («Настройки → Аккаунт»).\n'
              '2. Откройте список проектов, нажмите ⋮ рядом с проектом → «Поделиться».\n'
              '3. Введите Google-почту человека и нажмите «Пригласить».\n'
              '4. Он входит в AudioNotes с этой почтой и открывает «Приглашения» (конверт в списке проектов; точка на стрелке у названия проекта означает, что приглашение есть).\n\n'
              'Участниками управляют в ⋮ → «Участники». «Закрыть доступ» убирает всех; ваши задачи остаются на телефоне.\n\n'
              'Ошибки:\n'
              '• «Этот человек уже участник проекта» — ничего делать не нужно.\n'
              '• «Приглашение на этот адрес уже отправлено» — попросите открыть «Приглашения».\n'
              '• «Чтобы принять приглашение, войдите в аккаунт» — сначала войдите через Google.\n'
              '• «Не удалось принять приглашение» — проверьте интернет и повторите.',
        ),
      ),
    ],
  ),
  (
    title: _b('Google: account, Calendar and Drive',
        'Google: аккаунт, Календарь и Диск'),
    items: [
      _qa(
        _b('Do I need a Google account?', 'Нужен ли аккаунт Google?'),
        _b(
          'No. Without signing in, AudioNotes works offline and keeps everything on your phone. Signing in with Google is needed for Google Calendar, Google Drive backups and shared projects.\n\n'
              'Settings → Account → Sign in with Google. If you see "Sign in failed. Please check your connection", check the internet and that Google Play services are up to date, then try again.',
          'Нет. Без входа AudioNotes работает офлайн и хранит всё на телефоне. Вход через Google нужен для Google Календаря, копий на Google Диске и общих проектов.\n\n'
              '«Настройки → Аккаунт → Войти через Google». Если видите «Не удалось войти. Проверьте подключение к интернету», проверьте интернет и обновите сервисы Google Play, затем повторите.',
        ),
      ),
      _qa(
        _b('How to set up Google Calendar sync',
            'Как настроить синхронизацию с Google Календарём'),
        _b(
          '1. Sign in with Google (Settings → Account).\n'
              '2. Settings → Calendar Sync → turn on "Sync tasks to Google Calendar".\n'
              '3. Google asks for access to your calendar: allow it.\n'
              '4. Choose the Sync mode: Two-way (changes in the calendar come back to the app) or App → Calendar (the app only writes).\n'
              '5. Tap Sync now.\n\n'
              'Tasks with a due date or reminder appear in a separate calendar called "Voice ToDo". Turn it on in the Google Calendar app if you do not see it.',
          '1. Войдите через Google («Настройки → Аккаунт»).\n'
              '2. «Настройки → Синхронизация с календарём» → включите «Синхронизировать задачи с Google Календарём».\n'
              '3. Google попросит доступ к календарю — разрешите.\n'
              '4. Выберите режим: «В обе стороны» (изменения в календаре возвращаются в приложение) или «Приложение → Календарь» (приложение только записывает).\n'
              '5. Нажмите «Синхронизировать».\n\n'
              'Задачи со сроком или напоминанием появляются в отдельном календаре «Voice ToDo». Если его не видно, включите его в приложении Google Календарь.',
        ),
      ),
      _qa(
        _b('Google Calendar errors', 'Ошибки Google Календаря'),
        _b(
          'The reason is shown under the switch as "Last sync failed. …".\n\n'
              '• "Calendar permission denied" — you did not allow calendar access. Turn the switch on again and allow access.\n'
              '• "401 …" — the sign-in has expired. Settings → Account → Sign out, sign in again, then Sync now.\n'
              '• "403 … insufficient permissions / scopes" — calendar access was not granted. Turn sync off and on again and allow access.\n'
              '• "403 … has not been used / is disabled" — the Google Calendar API is turned off for the app in Google Cloud. This is fixed on the app\'s side: tell the developer.\n'
              '• "429 …" or "Rate limit" — Google is limiting requests. Wait a few minutes.\n'
              '• No connection / timeout — check the internet; the app retries on the next sync.\n'
              '• An event is missing — make sure the task has a due date or reminder and that the "Voice ToDo" calendar is visible.',
          'Причина показывается под переключателем: «Последняя синхронизация не удалась. …».\n\n'
              '• «Нет доступа к календарю» — доступ не разрешён. Включите переключатель снова и разрешите доступ.\n'
              '• «401 …» — вход устарел. «Настройки → Аккаунт → Выйти», войдите снова и нажмите «Синхронизировать».\n'
              '• «403 … insufficient permissions / scopes» — доступ к календарю не выдан. Выключите и снова включите синхронизацию и разрешите доступ.\n'
              '• «403 … has not been used / is disabled» — в Google Cloud для приложения выключен Google Calendar API. Это исправляется на стороне приложения — сообщите разработчику.\n'
              '• «429 …» или «Rate limit» — Google ограничивает запросы. Подождите несколько минут.\n'
              '• Нет связи / таймаут — проверьте интернет; приложение повторит при следующей синхронизации.\n'
              '• Событие не появилось — у задачи должен быть срок или напоминание, а календарь «Voice ToDo» должен быть включён.',
        ),
      ),
      _qa(
        _b('How to set up Google Drive backups',
            'Как настроить резервные копии на Google Диске'),
        _b(
          '1. Sign in with Google (Settings → Account).\n'
              '2. Settings → Backup & Restore → Backup Now.\n'
              '3. Google asks for access to Drive: allow it. The copy goes to the VoiceToDo/Backups folder.\n'
              '4. Optional: turn on Automatic backup and choose the Frequency.\n'
              '5. Optional: turn on Encrypt backups. Every copy then needs a password; without it the copy cannot be restored, so do not lose it.\n\n'
              'To restore on a new phone: install AudioNotes, sign in with the same Google account, open Backup & Restore and tap Restore next to a copy.',
          '1. Войдите через Google («Настройки → Аккаунт»).\n'
              '2. «Настройки → Резервные копии → Создать копию».\n'
              '3. Google попросит доступ к Диску — разрешите. Копия сохраняется в папку VoiceToDo/Backups.\n'
              '4. По желанию включите «Автоматические копии» и выберите частоту.\n'
              '5. По желанию включите «Шифровать копии». Тогда для каждой копии нужен пароль; без него копию не восстановить — не теряйте его.\n\n'
              'Восстановление на новом телефоне: установите AudioNotes, войдите тем же аккаунтом Google, откройте «Резервные копии» и нажмите «Восстановить» у нужной копии.',
        ),
      ),
      _qa(
        _b('Google Drive errors', 'Ошибки Google Диска'),
        _b(
          '• "Sign in with Google to use Drive backups" — sign in first (Settings → Account).\n'
              '• "No access to Google Drive. Tap Backup Now and allow access" — Drive access was not granted or was revoked. Tap Backup Now and allow access. If no request appears: Settings → Account → Sign out, then sign in again.\n'
              '• "Google Drive API is turned off for this app in Google Cloud" — fixed on the app\'s side: the developer must enable the Drive API in the app\'s Google Cloud project. Tell the developer.\n'
              '• "Google Drive is full" — free up space in Drive or buy more storage.\n'
              '• "No connection to Google Drive" — check the internet.\n'
              '• "Upload to Google Drive failed" / "Google Drive did not create the folder" — try again in a minute; if it repeats, sign out and back in.\n'
              '• "Failed to download backup from Drive" — check the internet and try again.\n'
              '• "Decryption failed. Please check your password" — the backup is encrypted with a different password.\n'
              '• "Backup checksum mismatch. The file may be corrupted" — the copy is damaged; restore an older one.\n'
              '• "This backup was created with a newer version of AudioNotes" — update the app first (Settings → About → Check).',
          '• «Войдите через Google, чтобы сохранять копии на Диск» — сначала войдите («Настройки → Аккаунт»).\n'
              '• «Нет доступа к Google Диску. Нажмите «Создать копию» и разрешите доступ» — доступ не выдан или отозван. Нажмите «Создать копию» и разрешите. Если запрос не появляется: «Настройки → Аккаунт → Выйти» и войдите снова.\n'
              '• «Для приложения не включён Google Drive API в Google Cloud» — исправляется на стороне приложения: разработчик должен включить Drive API в проекте Google Cloud. Сообщите разработчику.\n'
              '• «На Google Диске нет места» — освободите место на Диске или увеличьте хранилище.\n'
              '• «Нет связи с Google Диском» — проверьте интернет.\n'
              '• «Не удалось загрузить копию на Google Диск» / «Google Диск не создал папку» — повторите через минуту; если повторяется — выйдите из аккаунта и войдите снова.\n'
              '• «Не удалось скачать копию с Google Диска» — проверьте интернет и повторите.\n'
              '• «Не удалось расшифровать. Проверьте пароль» — копия зашифрована другим паролем.\n'
              '• «Контрольная сумма не совпадает. Возможно, файл повреждён» — копия испорчена, восстановите более старую.\n'
              '• «Копия создана в более новой версии AudioNotes» — сначала обновите приложение («О приложении → Проверить»).',
        ),
      ),
      _qa(
        _b('Export and import files', 'Экспорт и импорт файлов'),
        _b(
          'Settings → Backup & Restore:\n'
              '• Export as JSON or CSV and share the file (CSV opens in Excel and Google Sheets).\n'
              '• Import from file accepts JSON, CSV or an encrypted .gz backup. You see a preview first and choose Merge (add to what you have) or Replace.\n'
              '• "The file has no AudioNotes tasks" — the file has a different structure. In a CSV the first row should name the columns; a title column is required.',
          '«Настройки → Резервные копии»:\n'
              '• «Экспорт» в JSON или CSV — файл можно отправить куда угодно (CSV открывается в Excel и Google Таблицах).\n'
              '• «Импорт из файла» принимает JSON, CSV или зашифрованную копию .gz. Сначала показывается предпросмотр, и вы выбираете «Объединить» (добавить к имеющимся) или «Заменить».\n'
              '• «В файле нет задач AudioNotes» — у файла другая структура. В CSV первая строка должна содержать названия колонок; колонка title обязательна.',
        ),
      ),
    ],
  ),
  (
    title: _b('Notion', 'Notion'),
    items: [
      _qa(
        _b('How to connect Notion', 'Как подключить Notion'),
        _b(
          '1. On a computer open notion.so/my-integrations → New integration. Type: Internal; choose your workspace.\n'
              '2. In Capabilities turn on Read content, Update content and Insert content. To see people\'s names, also allow reading user information.\n'
              '3. Save and copy the Internal Integration Secret.\n'
              '4. In Notion open each database you want to sync → ••• (top right) → Connections → add your integration.\n'
              '5. In AudioNotes: Settings → Notion → Connect Notion, paste the secret into Integration secret and tap Connect.\n'
              '6. Choose a database for each project (or Do not sync).\n'
              '7. Tap Sync now.\n\n'
              'Sync goes both ways. Statuses, priorities and people come from the database, so the filters and the form use its names. Disconnect Notion keeps tasks in both places.',
          '1. На компьютере откройте notion.so/my-integrations → New integration. Тип: Internal; выберите рабочее пространство.\n'
              '2. В Capabilities включите Read content, Update content и Insert content. Чтобы видеть имена людей, разрешите и чтение данных пользователей.\n'
              '3. Сохраните и скопируйте Internal Integration Secret.\n'
              '4. В Notion откройте каждую базу, которую нужно синхронизировать → ••• (справа вверху) → Connections → добавьте вашу интеграцию.\n'
              '5. В AudioNotes: «Настройки → Notion → Подключить Notion», вставьте секрет в «Секрет интеграции» и нажмите «Подключить».\n'
              '6. Выберите базу для каждого проекта (или «Не синхронизировать»).\n'
              '7. Нажмите «Синхронизировать».\n\n'
              'Синхронизация идёт в обе стороны. Статусы, приоритеты и люди берутся из базы, поэтому фильтры и форма используют её названия. «Отключить Notion» оставляет задачи в обоих местах.',
        ),
      ),
      _qa(
        _b('Notion errors', 'Ошибки Notion'),
        _b(
          'Errors appear in the Notion section of Settings and as the sync icon at the top of the main screen (red means the last sync failed; tap it to see why).\n\n'
              '• "Could not connect to Notion" when connecting — the secret is wrong or incomplete. Copy it again from notion.so/my-integrations.\n'
              '• "Notion rejected the token. Check the integration secret" — the secret was regenerated or the integration was deleted. Disconnect Notion and connect with the new secret.\n'
              '• "The integration needs read, insert and update access" — turn on all three in the integration\'s Capabilities.\n'
              '• "Not found. Share the database with the integration" — the database is not connected: ••• → Connections → add the integration.\n'
              '• "No databases found" — no database is shared with the integration yet (same fix).\n'
              '• "Could not load databases" / "Could not reach Notion" — check the internet.\n'
              '• "Notion is rate limiting requests" — wait a minute; the app retries.\n'
              '• "Tasks not synced: N" and Notion\'s reason below — usually a value does not fit a database column (for example a status or option that no longer exists). Fix the option in Notion or edit the task, then Sync now.\n'
              '• "Reconnect Notion: the token is missing" — connect Notion again.\n'
              '• People show without names — allow the integration to read user information, then sync.',
          'Ошибки видны в разделе Notion в настройках и на значке синхронизации вверху главного экрана (красный — последняя синхронизация не удалась; нажмите, чтобы увидеть причину).\n\n'
              '• «Не удалось подключиться к Notion» при подключении — секрет неверный или скопирован не полностью. Скопируйте его заново на notion.so/my-integrations.\n'
              '• «Notion отклонил токен. Проверьте секрет интеграции» — секрет перевыпущен или интеграция удалена. Отключите Notion и подключите с новым секретом.\n'
              '• «Интеграции нужны права на чтение, добавление и изменение» — включите все три в Capabilities интеграции.\n'
              '• «Не найдено. Подключите базу к интеграции» — база не подключена: ••• → Connections → добавьте интеграцию.\n'
              '• «Базы не найдены» — ни одна база ещё не подключена к интеграции (то же решение).\n'
              '• «Не удалось загрузить базы» / «Нет связи с Notion» — проверьте интернет.\n'
              '• «Notion ограничивает запросы» — подождите минуту, приложение повторит.\n'
              '• «Не синхронизировано задач: N» и ниже причина от Notion — обычно значение не подходит колонке базы (например, такого статуса или варианта больше нет). Исправьте вариант в Notion или задачу и нажмите «Синхронизировать».\n'
              '• «Переподключите Notion: нет токена» — подключите Notion заново.\n'
              '• Люди без имён — разрешите интеграции читать данные пользователей и синхронизируйте.',
        ),
      ),
    ],
  ),
  (
    title: _b('AI and voice understanding', 'ИИ и понимание голоса'),
    items: [
      _qa(
        _b('Voice understanding and AI questions',
            'Понимание голоса и вопросы к ИИ'),
        _b(
          'Settings → AI Insights → Enable AI Insights. Choose a Provider (OpenAI, Anthropic or NVIDIA) and paste its API key. A free NVIDIA key: build.nvidia.com → API Keys.\n\n'
              'With a key, dictated and one-line tasks get their date, priority, project and the rest filled in, and the AI tab at the bottom lets you ask questions about your tasks. Turn on Save conversation history to keep the chats.\n\n'
              'If answers stop: check the key and the account balance with the provider, and the internet.',
          '«Настройки → Вопросы к ИИ → Включить вопросы к ИИ». Выберите сервис (OpenAI, Anthropic или NVIDIA) и вставьте его API-ключ. Бесплатный ключ NVIDIA: build.nvidia.com → API Keys.\n\n'
              'С ключом у надиктованных задач и задач «одной строкой» сами заполняются дата, приоритет, проект и остальное, а вкладка «ИИ» внизу позволяет задавать вопросы о задачах. Включите сохранение истории, чтобы хранить переписку.\n\n'
              'Если ответы перестали приходить: проверьте ключ и баланс у сервиса, а также интернет.',
        ),
      ),
    ],
  ),
  (
    title:
        _b('Appearance, widget and updates', 'Оформление, виджет и обновления'),
    items: [
      _qa(
        _b('Theme, language, card size, week start',
            'Тема, язык, размер карточек, начало недели'),
        _b(
          'Settings → Appearance: theme (System, Light, Dark), task card size (Small, Normal, Large) and the first day of the week. Settings → Language switches between Russian and English.',
          '«Настройки → Оформление»: тема (системная, светлая, тёмная), размер карточек задач (мелкие, обычные, крупные) и первый день недели. «Настройки → Язык» переключает русский и английский.',
        ),
      ),
      _qa(
        _b('Home screen widget', 'Виджет на рабочем столе'),
        _b(
          'Long-press an empty spot on the home screen → Widgets → AudioNotes, and drag the widget out. It shows today\'s tasks and buttons for voice and one-line input. It updates by itself whenever tasks change.',
          'Нажмите и удерживайте пустое место на рабочем столе → Виджеты → AudioNotes и перетащите виджет. Он показывает задачи на сегодня и кнопки голосового ввода и ввода одной строкой. Обновляется сам при любом изменении задач.',
        ),
      ),
      _qa(
        _b('App updates', 'Обновления приложения'),
        _b(
          'AudioNotes checks for new versions itself and offers to download and install them. You can also check in Settings → About → Check.\n\n'
              'The download runs in the background: the banner on the task list and a notification show its progress, so you can keep working or minimize the app. When it finishes, the Android installer opens (if the app was minimized, tap the notification).\n\n'
              '• "Allow installs from AudioNotes, then tap Install update" — Android asks for permission to install apps from AudioNotes; allow it once.\n'
              '• "Update check failed" — check the internet.\n'
              '• "The installed app and update use different signing keys" — this version cannot be installed over the current one; tell the developer.',
          'AudioNotes сам проверяет новые версии и предлагает скачать и установить их. Проверить вручную: «Настройки → О приложении → Проверить».\n\n'
              'Скачивание идёт в фоне: ход загрузки видно на плашке над списком задач и в уведомлении, поэтому можно продолжать работу или свернуть приложение. Когда загрузка закончится, откроется установщик Android (если приложение было свёрнуто, нажмите на уведомление).\n\n'
              '• «Разрешите установку из AudioNotes и нажмите «Установить»» — Android просит разрешение устанавливать приложения из AudioNotes; дайте его один раз.\n'
              '• «Не удалось проверить обновления» — проверьте интернет.\n'
              '• «Установленное приложение и обновление подписаны разными ключами» — эту версию нельзя поставить поверх текущей; сообщите разработчику.',
        ),
      ),
      _qa(
        _b('Show the tour again', 'Пройти обучение снова'),
        _b(
          'Settings → About → Show the tour again.',
          '«Настройки → О приложении → Пройти обучение снова».',
        ),
      ),
    ],
  ),
];
