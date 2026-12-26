// Russian interface strings, keyed by the English text in the code.
// A key that is missing here shows in English.

const ruStrings = <String, String>{
  // App and general
  'AudioNotes': 'AudioNotes',
  'Sign in failed. Please check your connection.':
      'Не удалось войти. Проверьте подключение к интернету.',
  'System': 'Система',
  'Same as phone': 'Как в системе',
  'Cancel': 'Отмена',
  'Save': 'Сохранить',
  'Delete': 'Удалить',
  'Close': 'Закрыть',
  'Clear': 'Очистить',
  'Add': 'Добавить',
  'Create': 'Создать',
  'Rename': 'Переименовать',
  'Remove': 'Удалить',
  'Update': 'Обновить',
  'Done': 'Готово',
  'Error': 'Ошибка',
  'Stop': 'Стоп',
  'Back': 'Назад',
  'Next': 'Далее',
  'Got it': 'Понятно',
  'Dismiss': 'Скрыть',
  'Try again': 'Повторить',
  'Error: {0}': 'Ошибка: {0}',
  'Go back': 'Назад',
  'Later': 'Позже',
  'Download': 'Скачать',
  'Version': 'Версия',

  // Calendar sync modes
  'Two-way': 'В обе стороны',
  'App → Calendar': 'Приложение → Календарь',
  'Calendar permission denied': 'Нет доступа к календарю',

  // Recurrence
  'Every day': 'Каждый день',
  'Every {0} days': 'Раз в {0} дн.',
  'Every week': 'Каждую неделю',
  'Every {0} weeks': 'Раз в {0} нед.',
  'Every weekday': 'По будням',
  'Every weekend': 'По выходным',
  'Every {0}': 'Еженедельно: {0}',
  'Every week on {0}': 'Еженедельно: {0}',
  'Every {0} weeks on {1}': 'Раз в {0} нед.: {1}',
  'Every {0} {1}': 'Ежемесячно: {1}, неделя {0}',
  'Every {0} months on {1} {2}': 'Раз в {0} мес.: {2}, неделя {1}',
  'Monthly on the {0}{1}': 'Ежемесячно, {0}-го числа',
  'Every {0} months on the {1}{2}': 'Раз в {0} мес., {1}-го числа',
  'Every month': 'Каждый месяц',
  'Every {0} months': 'Раз в {0} мес.',
  'Every year on {0}': 'Каждый год, {0}',
  'Every {0} years on {1}': 'Раз в {0} г., {1}',
  'Every year': 'Каждый год',
  'Every {0} years': 'Раз в {0} г.',
  '{0} & {1}': '{0} и {1}',
  'first': '1',
  'second': '2',
  'third': '3',
  'fourth': '4',
  'fifth': '5',
  'last': 'последняя',
  'Daily': 'Ежедневно',
  'Weekly': 'Еженедельно',
  'Monthly': 'Ежемесячно',
  'Yearly': 'Ежегодно',
  'Mo': 'Пн',
  'Tu': 'Вт',
  'We': 'Ср',
  'Th': 'Чт',
  'Fr': 'Пт',
  'Sa': 'Сб',
  'Su': 'Вс',
  'Monday': 'понедельник',
  'Tuesday': 'вторник',
  'Wednesday': 'среда',
  'Thursday': 'четверг',
  'Friday': 'пятница',
  'Saturday': 'суббота',
  'Sunday': 'воскресенье',
  'Repeat': 'Повтор',
  'Starts': 'Начало',
  'On the due date': 'В день срока',
  'Create task at': 'Создавать задачу в',
  'None': 'Нет',
  'Every': 'Каждые',
  'On day ': 'В день ',
  'On the ': 'В ',
  'Last': 'Последний',
  'January': 'Январь',
  'February': 'Февраль',
  'March': 'Март',
  'April': 'Апрель',
  'May': 'Май',
  'June': 'Июнь',
  'July': 'Июль',
  'August': 'Август',
  'September': 'Сентябрь',
  'October': 'Октябрь',
  'November': 'Ноябрь',
  'December': 'Декабрь',
  'On ': 'В ',
  'End': 'Окончание',
  'Never': 'Никогда',
  'Pick date': 'Выбрать дату',
  'After ': 'После ',

  // Updates
  'Version {0} downloaded. Ready to install.':
      'Версия {0} скачана и готова к установке.',
  'Checking for updates…': 'Проверка обновлений…',
  'Opening installer…': 'Открываю установщик…',
  'Android installer opened.': 'Установщик Android открыт.',
  'Allow installs from AudioNotes, then tap Install update.':
      'Разрешите установку из AudioNotes и нажмите «Установить».',
  'You’re using the latest version.': 'У вас последняя версия.',
  'Version {0} is available': 'Доступна версия {0}',
  'Download and install this update?': 'Скачать и установить обновление?',
  'Downloading update…': 'Скачиваю обновление…',
  'Opening Android installer…': 'Открываю установщик Android…',
  'APK saved, but Android found a signing-key conflict.':
      'APK сохранён, но Android нашёл конфликт ключей подписи.',
  'Downloaded APK belongs to a different app package.':
      'Скачанный APK относится к другому приложению.',
  'APK is saved. Tap Install update to try again.':
      'APK сохранён. Нажмите «Установить», чтобы попробовать снова.',
  'Update cannot be installed': 'Обновление не устанавливается',
  'Update check failed. Check your connection and GitHub Releases setup.':
      'Не удалось проверить обновления. Проверьте подключение к интернету.',
  'App updates': 'Обновления',
  'Check for a newer version': 'Проверить новую версию',
  'Check': 'Проверить',
  'Install update': 'Установить',
  'Remind me in a week': 'Напомнить через неделю',
  'The installed app and update use different signing keys.':
      'Установленное приложение и обновление подписаны разными ключами.',
  'Android only accepts an update signed with the same key. ':
      'Android принимает только обновление с тем же ключом. ',
  'The downloaded APK is kept. Uninstalling the current app may erase its local tasks; export a backup first.':
      'Скачанный APK сохранён. Удаление приложения может стереть задачи — сначала сделайте резервную копию.',

  // Dates
  'Today {0}': 'Сегодня {0}',
  'Yesterday {0}': 'Вчера {0}',
  ' at {0}': ' в {0}',
  'Today': 'Сегодня',
  'Tomorrow': 'Завтра',
  'Yesterday': 'Вчера',

  // AI Insights
  'AI Insights is disabled. Enable it in Settings.':
      'Вопросы к ИИ выключены. Включите их в настройках.',
  'Conversation history could not be saved.':
      'Не удалось сохранить историю разговора.',
  'Invalid API key. Check Settings → AI Insights.':
      'Неверный API-ключ. Проверьте Настройки → Вопросы к ИИ.',
  'Rate limit reached. Please wait a moment.':
      'Слишком много запросов. Подождите немного.',
  'AI service unavailable. Please try again.':
      'Сервис ИИ недоступен. Попробуйте ещё раз.',
  'Request timed out. Please try again.':
      'Время ожидания истекло. Попробуйте ещё раз.',
  'No response received. Please try again.':
      'Ответ не получен. Попробуйте ещё раз.',
  'Something went wrong. Please try again.':
      'Что-то пошло не так. Попробуйте ещё раз.',
  'AI History': 'История вопросов',
  'Clear all': 'Очистить всё',
  'No saved conversations.': 'Сохранённых разговоров нет.',
  'Clear all history?': 'Очистить всю историю?',
  'This will delete all saved conversations.':
      'Все сохранённые разговоры будут удалены.',
  'You': 'Вы',
  'AI Insights': 'Вопросы к ИИ',
  'History': 'История',
  'New conversation': 'Новый разговор',
  'AI Insights is disabled. Enable it in Settings → AI Insights.':
      'Вопросы к ИИ выключены. Включите их в Настройки → Вопросы к ИИ.',
  'Ask about your tasks…': 'Спросите о задачах…',
  'Ask about your tasks': 'Спросите о своих задачах',
  'What tasks are due today?': 'Какие задачи на сегодня?',
  'Do I have any overdue tasks?': 'Есть ли просроченные задачи?',
  'What are my high-priority tasks?': 'Какие задачи с высоким приоритетом?',
  'What is planned for this week?': 'Что запланировано на эту неделю?',
  'How many tasks have I completed?': 'Сколько задач я выполнил?',
  'Which project has the most open tasks?':
      'В каком проекте больше всего открытых задач?',
  'Are there any tasks without a due date?': 'Есть ли задачи без срока?',
  'What are my recurring tasks?': 'Какие у меня повторяющиеся задачи?',
  'Show me tasks by category': 'Покажи задачи по категориям',
  'What reminders do I have coming up?': 'Какие напоминания впереди?',
  'Which tasks are almost due?': 'У каких задач скоро срок?',
  'Give me a summary of everything': 'Дай общую сводку',

  // Backups
  'Manual': 'Вручную',
  'Replace': 'Заменить',
  'Merge': 'Объединить',
  'Delete all current data and replace with backup contents.':
      'Удалить текущие данные и заменить их содержимым копии.',
  'Keep current data and add/update with backup contents.':
      'Оставить текущие данные и дополнить их из копии.',
  'Failed to load backups: {0}': 'Не удалось загрузить копии: {0}',
  'Backup created: {0}': 'Копия создана: {0}',
  'Backup failed: {0}': 'Не удалось создать копию: {0}',
  'Delete failed: {0}': 'Не удалось удалить: {0}',
  'Restore complete. Reload the app to see all changes.':
      'Восстановление завершено. Перезапустите приложение, чтобы увидеть изменения.',
  'Restore failed: {0}': 'Не удалось восстановить: {0}',
  'Import complete.': 'Импорт завершён.',
  'Import failed: {0}': 'Не удалось импортировать: {0}',
  '{0} export ready.': 'Экспорт {0} готов.',
  'Export failed: {0}': 'Не удалось экспортировать: {0}',
  'Drive access denied. Enable it in your Google account settings.':
      'Нет доступа к Google Диску. Разрешите его в настройках аккаунта Google.',
  'Drive setup failed: {0}': 'Не удалось подключить Google Диск: {0}',
  'Backup & Restore': 'Резервные копии',
  'Google Drive': 'Google Диск',
  'Export': 'Экспорт',
  'Import': 'Импорт',
  'Connect Google Drive to enable cloud backups':
      'Подключите Google Диск для копий в облаке',
  'Enable Drive Backup': 'Включить копии на Google Диске',
  'Automatic backup': 'Автоматические копии',
  'Back up on app resume': 'Копировать при открытии приложения',
  'Frequency': 'Частота',
  'Encrypt backups': 'Шифровать копии',
  'Requires a password for each backup': 'Для каждой копии нужен пароль',
  'Automatic backup is disabled when encryption is on — password cannot be stored.':
      'При шифровании автоматические копии выключены: пароль нельзя сохранить.',
  'Backup password': 'Пароль копии',
  'Backup Now': 'Создать копию',
  'Last backup: {0}': 'Последняя копия: {0}',
  'No backups yet.': 'Копий пока нет.',
  'Export as {0}': 'Экспорт в {0}',
  'Import from file': 'Импорт из файла',
  'JSON, CSV, or encrypted .gz file': 'JSON, CSV или зашифрованный файл .gz',
  'Please enter a backup password.': 'Введите пароль копии.',
  'Import Preview': 'Что будет импортировано',
  'New tasks': 'Новые задачи',
  'Updated tasks': 'Обновлённые задачи',
  'Skipped tasks (same or older)': 'Пропущенные задачи (те же или старее)',
  'New projects': 'Новые проекты',
  'Total in file: {0} tasks, {1} projects':
      'Всего в файле: задач — {0}, проектов — {1}',
  'Restore strategy': 'Способ восстановления',
  'File password': 'Пароль файла',
  'Restore': 'Восстановить',
  'Delete backup?': 'Удалить копию?',
  'This will permanently delete "{0}" from Google Drive.':
      '«{0}» будет удалена с Google Диска навсегда.',
  'Backups': 'Копии',
  'Total size': 'Общий размер',
  'Oldest': 'Самая старая',
  'Newest': 'Самая новая',
  'Restore backup': 'Восстановить копию',

  // Calendar
  'Calendar': 'Календарь',
  'Month': 'Месяц',
  'No reminders on {0}': 'На {0} напоминаний нет',
  'No reminders on this day': 'В этот день напоминаний нет',

  // Notion
  'Notion': 'Notion',
  'Notion sync failed.': 'Не удалось синхронизировать с Notion.',
  'Connect Notion': 'Подключить Notion',
  'Two-way sync, one database per project':
      'Синхронизация в обе стороны, своя база для каждого проекта',
  'Notion connected': 'Notion подключён',
  'Choose a database for each project': 'Выберите базу для каждого проекта',
  'Sync now': 'Синхронизировать',
  'Not synced': 'Не синхронизируется',
  'Disconnect Notion': 'Отключить Notion',
  'Tasks stay in both places': 'Задачи останутся и там, и здесь',
  'Database for «{0}»': 'База для «{0}»',
  'Could not load databases.': 'Не удалось загрузить базы.',
  'No databases found. In Notion open the database → ••• → Connections and add your integration.':
      'Базы не найдены. В Notion откройте базу → ••• → Connections и добавьте интеграцию.',
  'Used by «{0}». Its synced tasks will move here.':
      'Используется проектом «{0}». Его задачи перейдут сюда.',
  'Do not sync': 'Не синхронизировать',
  'Could not connect to Notion.': 'Не удалось подключиться к Notion.',
  'Integration secret': 'Секрет интеграции',
  'Connecting…': 'Подключение…',
  'Connect': 'Подключить',
  'Notion user': 'Пользователь Notion',

  // Settings tour
  'Google Calendar': 'Google Календарь',
  'Turn this on to put tasks with a due date or reminder into the "Voice ToDo" calendar. Sync now shows what went wrong, if anything.':
      'Включите, чтобы задачи со сроком или напоминанием попадали в календарь «Voice ToDo». «Синхронизировать» покажет, если что-то пошло не так.',
  'Save your tasks to Google Drive and restore them on a new phone.':
      'Сохраняйте задачи на Google Диск и восстанавливайте их на новом телефоне.',
  'Connect Notion and choose a database for each project. Statuses, priorities and people then come from it, and changes sync both ways.':
      'Подключите Notion и выберите базу для каждого проекта. Статусы, приоритеты и люди берутся из неё, изменения синхронизируются в обе стороны.',
  'Voice understanding': 'Распознавание задач',
  'Add an OpenAI, Anthropic or free NVIDIA key here. Without it, a voice task keeps only its text: dates, priority and project are not picked up.':
      'Добавьте здесь ключ OpenAI, Anthropic или бесплатный NVIDIA. Без него у голосовой задачи остаётся только текст: срок, приоритет и проект не распознаются.',
  'See the tour again': 'Посмотреть обучение снова',
  'Start the tour from the beginning here whenever you like.':
      'Здесь можно в любой момент начать обучение заново.',

  // Settings
  'Settings': 'Настройки',
  'Account': 'Аккаунт',
  'Appearance': 'Оформление',
  'Language': 'Язык',
  'Ways to add tasks': 'Способы добавления задач',
  'Reminders': 'Напоминания',
  'Calendar Sync': 'Синхронизация с календарём',
  'Home Screen Widget': 'Виджет на рабочем столе',
  'About': 'О приложении',
  'Sign out': 'Выйти',
  'Offline Mode': 'Без аккаунта',
  'Not signed in': 'Вход не выполнен',
  'Sign in with Google': 'Войти через Google',
  'Theme': 'Тема',
  'Light': 'Светлая',
  'Dark': 'Тёмная',
  'Type a task': 'Ввести задачу',
  'The "+" button: a form with every field':
      'Кнопка «+»: форма со всеми полями',
  'Dictate a task': 'Надиктовать задачу',
  'The microphone button': 'Кнопка микрофона',
  'Write in one line': 'Написать одной строкой',
  'AI fills in the date, priority and project from one line':
      'ИИ сам заполнит срок, приоритет и проект по одной строке',
  'Turn on another way to hide this one':
      'Включите другой способ, чтобы скрыть этот',
  'Repeat high-priority reminders': 'Повторять напоминания важных задач',
  'Until you tap Done on the reminder or finish the task':
      'Пока вы не нажмёте «Готово» в напоминании или не выполните задачу',
  'Repeat every': 'Повторять каждые',
  'Repeat at most': 'Повторять не больше',
  'minutes': 'мин',
  'times': 'раз',
  '{0} min': '{0} мин',
  '{0} h': '{0} ч',
  'Synced at {0}': 'Синхронизировано в {0}',
  'Low': 'Низкий',
  'Medium': 'Средний',
  'High': 'Высокий',
  'From 1 to {0}': 'От 1 до {0}',
  'Sync tasks to Google Calendar':
      'Синхронизировать задачи с Google Календарём',
  'Tasks with a reminder or due date appear in "Voice ToDo" calendar':
      'Задачи с напоминанием или сроком появятся в календаре «Voice ToDo»',
  'Sync mode': 'Режим',
  'Voice ToDo': 'Voice ToDo',
  'Tasks not synced: {0}': 'Не синхронизировано задач: {0}',
  'Last sync failed. {0}': 'Последняя синхронизация не удалась. {0}',
  'No backups yet': 'Копий пока нет',
  'Long-press your home screen → Widgets → AudioNotes to add the widget.':
      'Нажмите и удерживайте рабочий стол → Виджеты → AudioNotes, чтобы добавить виджет.',
  'Show the tour again': 'Пройти обучение снова',
  'Open Source Licenses': 'Лицензии открытого ПО',
  'Enable AI Insights': 'Включить вопросы к ИИ',
  'Ask questions about your tasks': 'Задавайте вопросы о своих задачах',
  'Provider': 'Сервис',
  'Model': 'Модель',
  'NVIDIA API key': 'API-ключ NVIDIA',
  'API key override (optional)': 'Свой API-ключ (необязательно)',
  'Free key: build.nvidia.com → API Keys':
      'Бесплатный ключ: build.nvidia.com → API Keys',
  'Leave empty to use the --dart-define key':
      'Оставьте пустым, чтобы использовать встроенный ключ',
  'Save conversation history': 'Сохранять историю разговоров',
  'View history': 'Открыть историю',
  'Clear all history': 'Очистить всю историю',
  'Clear all AI history?': 'Очистить всю историю вопросов?',
  'This will permanently delete all saved conversations.':
      'Все сохранённые разговоры будут удалены навсегда.',
  'OpenAI': 'OpenAI',
  'Anthropic': 'Anthropic',
  'NVIDIA (free)': 'NVIDIA (бесплатно)',
  'Mock (offline)': 'Демо (без сети)',

  // Shared projects
  'You must be signed in to share projects.':
      'Чтобы делиться проектами, войдите в аккаунт.',
  'The Inbox cannot be shared.': 'Входящими поделиться нельзя.',
  "This user hasn't registered with Voice ToDo yet.":
      'Этот пользователь ещё не зарегистрирован в приложении.',
  'This person is already a member of the project.':
      'Этот человек уже участник проекта.',
  'Invitation sent to {0}': 'Приглашение отправлено: {0}',
  'An invitation has already been sent to this address.':
      'Приглашение на этот адрес уже отправлено.',
  'Failed to share project. Please try again.':
      'Не удалось поделиться проектом. Попробуйте ещё раз.',
  'You must be signed in to accept invitations.':
      'Чтобы принять приглашение, войдите в аккаунт.',
  'You joined "{0}"': 'Вы присоединились к «{0}»',
  'Failed to accept invitation. Please try again.':
      'Не удалось принять приглашение. Попробуйте ещё раз.',
  'Failed to decline invitation.': 'Не удалось отклонить приглашение.',
  'Only the owner can stop sharing.': 'Закрыть доступ может только владелец.',
  'Sharing stopped.': 'Доступ закрыт.',
  'Failed to stop sharing.': 'Не удалось закрыть доступ.',
  'Failed to remove member.': 'Не удалось удалить участника.',
  'Invitations': 'Приглашения',
  'No pending invitations': 'Новых приглашений нет',
  'From {0} ({1})': 'От {0} ({1})',
  'Sent {0}': 'Отправлено {0}',
  'Decline': 'Отклонить',
  'Accept': 'Принять',
  'Members — {0}': 'Участники — {0}',
  'Stop Sharing': 'Закрыть доступ',
  'Remove member?': 'Удалить участника?',
  '{0} ({1}) will lose access to this project.':
      '{0} ({1}) потеряет доступ к проекту.',
  'Stop sharing?': 'Закрыть доступ?',
  'All members will lose access. Tasks remain on your device.':
      'Все участники потеряют доступ. Задачи останутся на вашем телефоне.',
  'Owner': 'Владелец',
  'Joined {0}': 'Присоединился {0}',
  'Share "{0}"': 'Поделиться «{0}»',
  'Enter the email address of a Voice ToDo user.':
      'Введите email пользователя приложения.',
  'Send invite': 'Пригласить',
  'Please enter an email address.': 'Введите email.',
  'Please enter a valid email address.': 'Введите правильный email.',

  // Categories and priorities
  'Shopping': 'Покупки',
  'Work': 'Работа',
  'Personal': 'Личное',
  'Health': 'Здоровье',
  'Finance': 'Финансы',
  'Home': 'Дом',
  'Family': 'Семья',
  'Travel': 'Путешествия',
  'Education': 'Учёба',
  'Other': 'Другое',

  // Task errors
  'Failed to load tasks. Please restart the app.':
      'Не удалось загрузить задачи. Перезапустите приложение.',
  'Could not create recurring tasks.':
      'Не удалось создать повторяющиеся задачи.',
  'AI analysis failed. The task was saved as plain text; check the AI key and internet connection.':
      'ИИ не разобрал задачу, она сохранена как текст. Проверьте ключ ИИ и интернет.',
  'Failed to save task.': 'Не удалось сохранить задачу.',
  'Task saved, but reminder failed. Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.':
      'Задача сохранена, но напоминание не поставлено. Разрешите «Будильники и напоминания»: Настройки → Приложения → AudioNotes.',
  'Failed to update task.': 'Не удалось обновить задачу.',
  'Failed to delete task.': 'Не удалось удалить задачу.',
  'Could not save changes.': 'Не удалось сохранить изменения.',
  'Saved, but reminder failed. Grant "Alarms & Reminders" in Settings → Apps → AudioNotes.':
      'Сохранено, но напоминание не поставлено. Разрешите «Будильники и напоминания»: Настройки → Приложения → AudioNotes.',
  'Could not save occurrence.': 'Не удалось сохранить повтор.',
  'Could not update subtask.': 'Не удалось обновить подзадачу.',
  'Speech recognition is not available on this device.':
      'Распознавание речи на этом устройстве недоступно.',
  'No internet. Offline recognition may be limited.':
      'Нет интернета. Распознавание без сети может работать хуже.',
  'Could not recognize speech. Please try again.':
      'Не удалось распознать речь. Попробуйте ещё раз.',

  // Task list tour
  'Add a task by voice': 'Добавьте задачу голосом',
  'Tap the microphone and say what to do. Add a due date, priority, project or repeat in the same sentence: the recording window shows which words to use.':
      'Нажмите на микрофон и скажите, что сделать. Срок, приоритет, проект или повтор можно назвать в той же фразе: окно записи подскажет нужные слова.',
  'Or type it': 'Или введите текстом',
  'The plus button opens the full form: description, status, due date, reminder, repeat and subtasks.':
      'Кнопка «+» открывает полную форму: описание, статус, срок, напоминание, повтор и подзадачи.',
  'Work with a task': 'Работа с задачей',
  'Tap the circle to complete the task. Tap the card to show its subtasks, the pencil to edit it, or swipe it left to delete.':
      'Нажмите на кружок, чтобы выполнить задачу. Нажмите на карточку, чтобы увидеть подзадачи, на карандаш — чтобы изменить, смахните влево — чтобы удалить.',
  'Press and hold': 'Нажмите и удерживайте',
  'Change several at once': 'Меняйте несколько сразу',
  'Press and hold a task to select it, then tap the others. Set a status for all of them or delete them together.':
      'Удерживайте задачу, чтобы выделить её, затем нажмите на другие. Задайте всем статус или удалите их вместе.',
  'Filter the list': 'Фильтры',
  'Show tasks by priority, status or due date. With Notion connected, the names come from your database.':
      'Показывайте задачи по приоритету, статусу или сроку. С Notion названия берутся из вашей базы.',
  'Sort': 'Сортировка',
  'Order tasks by date, priority, title or when they were finished.':
      'Упорядочьте задачи по дате, приоритету, названию или времени выполнения.',
  'Projects': 'Проекты',
  'Tap the project name to switch projects or create a new one. Each project can sync with its own Notion database.':
      'Нажмите на название проекта, чтобы переключиться или создать новый. Каждый проект может синхронизироваться со своей базой Notion.',
  'See your tasks day by day.': 'Смотрите задачи по дням.',
  'Sync and settings': 'Синхронизация и настройки',
  'Connect Google Calendar, Notion and Google Drive backups here. The tour continues when you open it.':
      'Здесь подключаются Google Календарь, Notion и копии на Google Диске. Обучение продолжится, когда вы их откроете.',
  'Tap': 'Нажмите',
  'Skip tour': 'Пропустить обучение',

  // Task list
  'Cancel selection': 'Отменить выделение',
  '{0} selected': 'Выбрано: {0}',
  'Select all': 'Выбрать все',
  'Set status': 'Задать статус',
  '{0} / {1} completed': 'Выполнено {0} из {1}',
  'Calendar view': 'Календарь',
  'Sort tasks': 'Сортировка',
  'Tasks': 'Задачи',
  'AI': 'ИИ',
  'Time': 'Время',
  'Reminder time': 'Время напоминания',
  'Search tasks': 'Поиск задач',
  'Clear search': 'Очистить поиск',
  'No tasks match these filters': 'Нет задач по этим фильтрам',
  'No tasks match your search': 'Ничего не найдено',
  'New project detected': 'Найден новый проект',
  'Add «{0}» as a new project?': 'Добавить «{0}» как новый проект?',
  'Use current': 'Оставить текущий',
  'Create «{0}»': 'Создать «{0}»',
  'Drag to reorder': 'Перетащите, чтобы изменить порядок',
  'No tasks in this project': 'В этом проекте нет задач',
  'Add task': 'Добавить задачу',
  'Add task by voice': 'Добавить задачу голосом',
  'Add task in one line': 'Добавить задачу одной строкой',
  'Newest first': 'Сначала новые',
  'Oldest first': 'Сначала старые',
  'By due date': 'По сроку',
  'By priority': 'По приоритету',
  'A – Z': 'А – Я',
  'Recently completed': 'Недавно выполненные',
  'Manual (drag to reorder)': 'Вручную',
  'This week': 'На этой неделе',
  'Next week': 'На следующей неделе',
  'No tasks yet': 'Задач пока нет',
  'Tap the microphone button below\nand dictate your first task.':
      'Нажмите на микрофон внизу\nи надиктуйте первую задачу.',
  'Syncing…': 'Синхронизация…',
  'Offline': 'Нет сети',
  'Sync failed': 'Ошибка синхронизации',
  'Not synced yet': 'Ещё не синхронизировано',
  'Synced {0}': 'Синхронизировано {0}',
  'just now': 'только что',
  '{0} min ago': '{0} мин назад',
  '{0} h ago': '{0} ч назад',
  '{0} d ago': '{0} дн. назад',
  '{0}. Tap to sync now.': '{0}. Нажмите, чтобы синхронизировать.',
  'Delete task?': 'Удалить задачу?',
  'Delete {0} tasks?': 'Удалить задачи ({0})?',
  'Subtasks {0}/{1}': 'Подзадачи {0}/{1}',
  'Completed {0}': 'Выполнено {0}',
  'Mark task active': 'Вернуть в работу',
  'Mark task completed': 'Отметить выполненной',

  // Edit task
  'Edit task': 'Изменить задачу',
  'New task': 'Новая задача',
  'Title': 'Название',
  'Description': 'Описание',
  'Status': 'Статус',
  'Assignee': 'Исполнитель',
  'To see names, allow the Notion integration to read user information, then sync.':
      'Чтобы видеть имена, разрешите интеграции Notion читать данные пользователей и синхронизируйте.',
  'Project': 'Проект',
  'Category': 'Категория',
  'Priority': 'Приоритет',
  'Reminder': 'Напоминание',
  'No reminder': 'Без напоминания',
  'Clear reminder': 'Убрать напоминание',
  'No time set': 'Время не задано',
  'Clear time': 'Убрать время',
  'Due date': 'Срок',
  'No due date': 'Без срока',
  'Clear date': 'Убрать дату',
  'Subtasks': 'Подзадачи',
  'Subtask…': 'Подзадача…',
  'Clear recurrence': 'Убрать повтор',
  'Title cannot be empty': 'Введите название',
  'Subtask {0} cannot be empty': 'Подзадача {0} пустая',
  'Edit recurring task': 'Изменение повторяющейся задачи',
  'Which occurrences do you want to change?': 'Какие повторы изменить?',
  'This occurrence': 'Только этот',
  'Entire series': 'Все повторы',

  // Projects
  'New': 'Новый',
  'New project': 'Новый проект',
  'Project name…': 'Название проекта…',
  'Rename project': 'Переименовать проект',
  'Delete project?': 'Удалить проект?',
  'All tasks in «{0}» will be moved to Inbox.':
      'Все задачи из «{0}» перейдут во Входящие.',
  'Notion: {0}': 'Notion: {0}',
  'Project options': 'Действия с проектом',
  'Share': 'Поделиться',
  'Members': 'Участники',

  // Filters
  'No priority': 'Без приоритета',
  'Due': 'Срок',
  'Any {0}': 'Любой: {0}',
  '{0} filter': 'Фильтр: {0}',

  // One line and voice
  'What to write': 'Что написать',
  'What to say': 'Что сказать',
  'These words work once an AI key is added in Settings → AI Insights. Without it, the task keeps only the text.':
      'Эти слова работают, если в Настройки → Вопросы к ИИ добавлен ключ. Без него у задачи остаётся только текст.',
  'Initializing…': 'Подготовка…',
  'Listening…': 'Слушаю…',
  'Recognizing the last words…': 'Дослушиваю последние слова…',
  'Tap mic to start': 'Нажмите на микрофон',
  'Short pauses resume automatically. Recording stops after one minute.':
      'Короткие паузы не прерывают запись. Запись длится до одной минуты.',
  'Your words will appear here…': 'Здесь появятся ваши слова…',
  'Add Task': 'Добавить задачу',

  // Welcome
  'Organise your life with AI.': 'Управляйте делами с помощью ИИ.',
  'Signing in…': 'Вход…',
  'Continue with Google': 'Продолжить с Google',
  'Continue Offline': 'Продолжить без аккаунта',
  'Call Anna tomorrow at 10, urgent': 'Позвонить Анне завтра в 10, срочно',
  'Sign in with Google to use Drive backups.':
      'Войдите через Google, чтобы сохранять копии на Диск.',
  'No connection to Google Drive.': 'Нет связи с Google Диском.',
  'No access to Google Drive. Tap "Create backup" and allow access.':
      'Нет доступа к Google Диску. Нажмите «Создать копию» и разрешите доступ.',
  'Google Drive API is turned off for this app in Google Cloud.':
      'Для приложения не включён Google Drive API в Google Cloud.',
  'Google Drive is full.': 'На Google Диске нет места.',
  'Google Drive did not create the folder.': 'Google Диск не создал папку.',
  'Upload to Google Drive failed.':
      'Не удалось загрузить копию на Google Диск.',
  'Failed to download backup from Drive.':
      'Не удалось скачать копию с Google Диска.',
  'Failed to decompress backup. The file may be corrupted.':
      'Не удалось распаковать копию. Возможно, файл повреждён.',
  'Invalid backup format. The file may be corrupted.':
      'Неверный формат файла. Возможно, он повреждён.',
  'The file has no AudioNotes tasks.': 'В файле нет задач AudioNotes.',
  'Decryption failed. Please check your password.':
      'Не удалось расшифровать. Проверьте пароль.',
  'Backup checksum mismatch. The file may be corrupted.':
      'Контрольная сумма не совпадает. Возможно, файл повреждён.',
  'No tasks found in the file.': 'В файле не найдено задач.',
  'CSV keeps only the title, status, priority, category, project and due date. Subtasks, reminders and notes are not included.':
      'В CSV есть только название, статус, приоритет, категория, проект и срок. Подзадачи, напоминания и заметки не переносятся.',
  'Recognition language': 'Язык распознавания',
  'Starts with the app language. If words come out wrong, choose one':
      'Сначала язык приложения. Если слова путаются, выберите один',
  'Only this language is recognized': 'Распознаётся только этот язык',
  'Automatic': 'Автоматически',
  'Nothing is due on this day': 'На этот день ничего не запланировано',
  'What needs doing?': 'Что нужно сделать?',
  'Enter task description': 'Описание задачи',
  'Edit': 'Изменить',
  'Task card size': 'Размер карточек задач',
  'Small': 'Мелкие',
  'Normal': 'Обычные',
  'Large': 'Крупные',
  'Verifying update…': 'Проверка обновления…',
  'Install': 'Установить',
  'Downloading AudioNotes {0}': 'Скачивается AudioNotes {0}',
  'AudioNotes {0} is downloaded': 'AudioNotes {0} скачан',
  'Tap to install the update': 'Нажмите, чтобы установить обновление',
  'Download failed. Check your connection and try again.':
      'Не удалось скачать. Проверьте интернет и попробуйте ещё раз.',
  'Downloading update… {0}%. You can keep using the app.':
      'Скачивается обновление… {0}%. Можно пользоваться приложением.',
  'Downloading version {0}… {1}%': 'Скачивается версия {0}… {1}%',
  'You can keep working; it goes on in the background':
      'Можно продолжать работу — загрузка идёт в фоне',
  'Version {0} is downloaded': 'Версия {0} скачана',
  'New subtasks on top': 'Новые подзадачи сверху',
  'Off: new subtasks are added at the end of the list':
      'Если выключено, новые подзадачи добавляются в конец списка',
  'Week starts on': 'Первый день недели',
  'Help & FAQ': 'Справка и вопросы',
  'Every feature, Google and Notion setup, errors and fixes':
      'Все функции, настройка Google и Notion, ошибки и решения',
  'Search help': 'Поиск по справке',
  'Nothing found': 'Ничего не найдено',
  'Could not reach Notion.': 'Нет связи с Notion.',
  'Reconnect Notion: the token is missing.':
      'Переподключите Notion: нет токена.',
  'Notion rejected the token. Check the integration secret.':
      'Notion отклонил токен. Проверьте секрет интеграции.',
  'The integration needs read, insert and update access.':
      'Интеграции нужны права на чтение, добавление и изменение.',
  'Not found. Share the database with the integration.':
      'Не найдено. Подключите базу к интеграции.',
  'Notion is rate limiting requests. Try again later.':
      'Notion ограничивает запросы. Попробуйте позже.',
};
