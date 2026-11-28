part of 'app_localizations.dart';

mixin _CalendarStrings on _LocalizationStringsBase {
  String get month => isRu ? 'Месяц' : 'Month';
  String get week => isRu ? 'Неделя' : 'Week';
  String get agenda => isRu ? 'Список' : 'Agenda';
  String get agendaCollapseDay =>
      isRu ? 'Свернуть события дня' : 'Collapse day events';
  String get agendaExpandDay =>
      isRu ? 'Развернуть события дня' : 'Expand day events';
  String get agendaCollapseAll => isRu ? 'Свернуть всё' : 'Collapse all';
  String get agendaExpandAll => isRu ? 'Развернуть всё' : 'Expand all';
  String get year => isRu ? 'Год' : 'Year';
  String get previousPeriod => isRu ? 'Предыдущий период' : 'Previous period';
  String get nextPeriod => isRu ? 'Следующий период' : 'Next period';
  String get previousDay => isRu ? 'Предыдущий день' : 'Previous day';
  String get nextDay => isRu ? 'Следующий день' : 'Next day';
  String get today => isRu ? 'Сегодня' : 'Today';
  String get editEvent => isRu ? 'Редактировать событие' : 'Edit event';
  String get duplicateEntry => isRu ? 'Дублировать' : 'Duplicate';
  String get deleteEvent => isRu ? 'Удалить событие' : 'Delete event';
  String get deleteEventConfirm => isRu
      ? 'Удалить это событие? Действие нельзя отменить.'
      : 'Delete this event? This cannot be undone.';
  String get deleteRecurringEventConfirm => isRu
      ? 'Удалить это событие и все его повторения? Действие нельзя отменить.'
      : 'Delete this event and all of its repeats? This cannot be undone.';
  String get scheduleEventHint => isRu
      ? 'Изменения сохранятся только для этого дня. Правило расписания — в «Рабочие расписания».'
      : 'Changes apply to this day only. Edit the rule in Work schedules.';
  String get scheduleEventDeleteHint => isRu
      ? 'Событие из расписания нельзя удалить здесь. Удалите правило в «Рабочие расписания».'
      : 'Schedule events cannot be deleted here. Remove the rule in Work schedules.';
  String get revertScheduleOverride =>
      isRu ? 'Вернуть как в расписании' : 'Revert to schedule';
  String get revertScheduleOverrideConfirm => isRu
      ? 'Сбросить изменения этого дня и вернуть смену из правила расписания?'
      : 'Discard changes for this day and restore the shift from the schedule rule?';
  String get scheduleOverrideDeleteHint => isRu
      ? 'Чтобы убрать изменения дня, откройте смену и нажмите «Вернуть как в расписании».'
      : 'To discard day changes, open the shift and tap “Revert to schedule”.';
  String get editRecurrenceSeriesBanner => isRu
      ? 'Редактируется вся серия повторений'
      : 'Editing the entire recurrence series';
  String get editRecurrenceScopeLabel =>
      isRu ? 'Применить изменения' : 'Apply changes to';
  String get editThisOccurrence =>
      isRu ? 'Только этот день' : 'This occurrence only';
  String get editWholeSeries => isRu ? 'Вся серия' : 'Entire series';
  String get editSchedule =>
      isRu ? 'Редактировать расписание' : 'Edit schedule';
  String get editScheduleTitle =>
      isRu ? 'Редактировать расписание' : 'Edit schedule';
  String get newScheduleTitle => isRu ? 'Новое расписание' : 'New schedule';
  String get fromWorkSchedule =>
      isRu ? 'Из рабочего расписания' : 'From work schedule';
  String get fromBookingSession => isRu ? 'Из бронирования' : 'From booking';
  String get colorFilterNoMatches => isRu
      ? 'Нет событий выбранных цветов'
      : 'No events match the selected colors';
  String get colorFilterNoMatchesHint => isRu
      ? 'Сбросьте фильтр или выберите другие цвета'
      : 'Reset the filter or pick other colors';
  String get addEvent => isRu ? 'Добавить' : 'Add';
  String get undatedEntryLabel => isRu ? 'Без даты' : 'No date';
  String get undatedEntryHint => isRu
      ? 'Попадёт во входящие, пока не перенесёте на день'
      : 'Goes to Inbox until you schedule a day';
  String get inboxIncomingTab => isRu ? 'Входящие' : 'Incoming';
  String get inboxBookingTab => isRu ? 'Запись' : 'Bookings';
  String get inboxIncomingEmpty =>
      isRu ? 'Нет новых событий от семьи' : 'No new family events';
  String get inboxBookingEmpty =>
      isRu ? 'Нет заявок на запись' : 'No booking requests';
  String get inboxLocalBellTooltip =>
      isRu ? 'Напомнить на этом устройстве' : 'Remind on this device';
  String get inboxLocalBellClearTooltip =>
      isRu ? 'Снять локальное напоминание' : 'Remove local reminder';
  String get inboxUnknownAuthor => isRu ? 'Участник' : 'Member';
  String get undatedInboxSectionTitle => isRu ? 'Без даты' : 'Unscheduled';
  String get undatedInboxEmpty => isRu
      ? 'Нет заметок и чек-листов без даты'
      : 'No unscheduled notes or checklists';
  String get addUndatedNote =>
      isRu ? 'Заметка без даты' : 'Note without a date';
  String get scheduleOnDayAction => isRu ? 'Назначить день' : 'Schedule a day';
  String get addEntryTitleHint => isRu ? 'Добавьте название' : 'Add title';
  String get allDay => isRu ? 'Весь день' : 'All day';
  String get myCalendar => isRu ? 'Мой календарь' : 'My calendar';
  String get addDescriptionHint =>
      isRu ? 'Добавьте описание' : 'Add description';
  String get defaultEventColor => isRu ? 'Цвет по умолчанию' : 'Default color';
  String get addNotification =>
      isRu ? 'Добавить уведомление' : 'Add notification';
  String get dateLabel => isRu ? 'Дата' : 'Date';
  String get eventStartDateLabel => isRu ? 'Начало' : 'Start';
  String get eventEndDateLabel => isRu ? 'Конец' : 'End';
  String eventFormDateShort(DateTime date) {
    final locale = isRu ? 'ru' : 'en';
    return DateFormat('d MMM', locale).format(date.toLocal());
  }

  String get entryProfileLabel => isRu ? 'Профиль' : 'Profile';
  String eventFormDateLabel(DateTime date) {
    final locale = isRu ? 'ru' : 'en';
    return DateFormat('EEE, d MMM y', locale).format(date.toLocal());
  }

  String dayHeaderTitle(DateTime date) {
    final locale = isRu ? 'ru' : 'en';
    return DateFormat('d MMMM', locale).format(date.toLocal());
  }

  String get createEvent => isRu ? 'Создать событие' : 'Create event';
  String get createEntryTitle => isRu ? 'Что создать?' : 'What to create?';
  String createEntryForDate(DateTime date) =>
      isRu ? 'Создать на ${fullDate(date)}' : 'Create for ${fullDate(date)}';
  String createBarSlotLabel(String timeRange) =>
      isRu ? 'Слот $timeRange' : 'Slot $timeRange';
  String get createForDayAction => isRu ? 'Создать…' : 'Create…';
  String get entryKindEvent => isRu ? 'Событие' : 'Event';
  String get entryKindNote => isRu ? 'Заметка' : 'Note';
  String get entryKindChecklist => isRu ? 'Чек-лист' : 'Checklist';
  String get entryKindEventHint => isRu
      ? 'С временем, напоминанием и повтором'
      : 'With time, reminders, and recurrence';
  String get entryKindNoteHint =>
      isRu ? 'Текст на дату без времени' : 'Text for a date without time';
  String get entryKindChecklistHint =>
      isRu ? 'Список задач на день' : 'Task list for the day';
  String get entryKindWorkSchedule =>
      isRu ? 'Рабочее расписание' : 'Work schedule';
  String get entryKindWorkScheduleHint => isRu
      ? 'Циклические смены и повторяющиеся рабочие дни'
      : 'Recurring shifts and work-day patterns';
  String get entryKindSavingsGoal => isRu ? 'Цель накопления' : 'Savings goal';
  String get entryKindSavingsGoalHint => isRu
      ? 'Сумма к дате и проекция на календарь'
      : 'Target amount by date, shown on the calendar';
  String get createNote => isRu ? 'Создать заметку' : 'Create note';
  String get createChecklist => isRu ? 'Создать чек-лист' : 'Create checklist';
  String get editNote => isRu ? 'Редактировать заметку' : 'Edit note';
  String get editChecklist =>
      isRu ? 'Редактировать чек-лист' : 'Edit checklist';
  String get addNote => isRu ? 'Добавить заметку' : 'Add note';
  String get addChecklist => isRu ? 'Добавить чек-лист' : 'Add checklist';
  String get emptyNoteBody =>
      isRu ? 'Введите текст заметки' : 'Enter note text';
  String get emptyChecklistItems =>
      isRu ? 'Добавьте хотя бы одну задачу' : 'Add at least one checklist item';
  String get defaultNoteTitle => isRu ? 'Заметка' : 'Note';
  String get defaultChecklistTitle => isRu ? 'Чек-лист' : 'Checklist';
  String get noteTitleOptional =>
      isRu ? 'Заголовок (необязательно)' : 'Title (optional)';
  String createEntryTitleForKind(CalendarEntryKind kind) {
    switch (kind) {
      case CalendarEntryKind.event:
        return createEvent;
      case CalendarEntryKind.note:
        return createNote;
      case CalendarEntryKind.checklist:
        return createChecklist;
      case CalendarEntryKind.savingsGoal:
        return addSavingsGoal;
    }
  }

  String editEntryTitleForKind(CalendarEntryKind kind) {
    switch (kind) {
      case CalendarEntryKind.event:
        return editEvent;
      case CalendarEntryKind.note:
        return editNote;
      case CalendarEntryKind.checklist:
        return editChecklist;
      case CalendarEntryKind.savingsGoal:
        return editSavingsGoalTitle;
    }
  }

  String viewEntryTitleForKind(CalendarEntryKind kind) {
    switch (kind) {
      case CalendarEntryKind.event:
        return entryKindEvent;
      case CalendarEntryKind.note:
        return entryKindNote;
      case CalendarEntryKind.checklist:
        return entryKindChecklist;
      case CalendarEntryKind.savingsGoal:
        return entryKindSavingsGoal;
    }
  }

  String get create => isRu ? 'Создать' : 'Create';
  String get notes => isRu ? 'Заметки' : 'Notes';
  String get eventAmountFieldLabel => isRu ? 'Сумма, ₽' : 'Amount, ₽';
  String get eventAmountFieldHint =>
      isRu ? 'Например, оплата за заказ' : 'e.g. payment for a job';
  String get incomeGiftLabel => isRu ? 'Подарок / без оплаты' : 'Gift / unpaid';
  String get incomeGiftHint => isRu
      ? 'Сумма не учитывается в статистике дохода'
      : 'Amount is excluded from income statistics';
  String get recurrenceUntilLabel => isRu ? 'Повторять до' : 'Repeat until';
  String get recurrenceUntilClear =>
      isRu ? 'Без даты окончания' : 'No end date';
  String get shiftQuickSkip => isRu ? 'Пропустить' : 'Skip shift';
  String get shiftQuickUnskip => isRu ? 'Вернуть смену' : 'Unskip';
  String durationHoursMinutes(int totalMinutes) {
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours <= 0) {
      return isRu ? '$minutes мин' : '$minutes min';
    }
    if (minutes == 0) {
      return isRu ? '$hours ч' : '$hours h';
    }
    return isRu ? '$hours ч $minutes мин' : '$hours h $minutes min';
  }

  String shiftQuickOvertime(int minutes) {
    if (minutes <= 0) {
      return isRu ? 'Сверхурочные' : 'Overtime';
    }
    final value = durationHoursMinutes(minutes);
    return isRu ? 'Сверхурочные · $value' : 'Overtime · $value';
  }

  String get overtimePickerTitle => isRu ? 'Сверхурочные' : 'Overtime';

  String get shiftQuickSkipCompact => isRu ? 'Пропуск' : 'Skip';
  String get shiftQuickUnskipCompact => isRu ? 'Вернуть' : 'Back';
  String shiftQuickOvertimeCompact(int minutes) {
    if (minutes <= 0) return isRu ? 'СУ' : 'OT';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return '$hours:${rest.toString().padLeft(2, '0')}';
  }

  String get invalidAmount =>
      isRu ? 'Укажите сумму больше 0' : 'Enter an amount greater than 0';
  String get pomodoroSwitchLabel =>
      isRu ? 'Таймер концентрации' : 'Pomodoro';
  String get pomodoroSwitchHint => isRu
      ? 'Таймер фокуса для этого события. Интервалы по умолчанию — в Настройки → Время.'
      : 'Focus timer linked to this event. Default intervals are in Settings → Time.';
  String get pomodoroWorkMinutesLabel => isRu ? 'Работа, мин' : 'Work, min';
  String get pomodoroBreakMinutesLabel => isRu ? 'Перерыв, мин' : 'Break, min';
  String get settingsSectionPomodoro =>
      isRu ? 'Таймер концентрации' : 'Pomodoro';
  String get pomodoroSettingsHint => isRu
      ? 'Работа и отдых для новых событий. В самом событии интервалы можно изменить.'
      : 'Work and break for new events. You can still change them on the event.';
  String pomodoroDurationSummary(int minutes) {
    return durationHoursMinutes(minutes);
  }

  String pomodoroSessionsLine(int completed) =>
      isRu ? 'Сессий: $completed' : 'Sessions: $completed';
  String get pomodoroStart => isRu ? 'Старт' : 'Start';
  String get pomodoroPause => isRu ? 'Пауза' : 'Pause';
  String get pomodoroReset => isRu ? 'Сброс' : 'Reset';
  String get pomodoroStartWork => isRu ? 'Старт задачи' : 'Start work';
  String get pomodoroStartBreak => isRu ? 'Перерыв' : 'Break';
  String get pomodoroEndSession => isRu ? 'Остановить' : 'Stop session';
  String get pomodoroPhaseWork => isRu ? 'Работа' : 'Work';
  String get pomodoroPhaseBreak => isRu ? 'Перерыв' : 'Break';
  String get pomodoroOpenTimer =>
      isRu ? 'Таймер концентрации' : 'Pomodoro';
  String pomodoroLiveRunning(String time, String phase) => isRu
      ? 'Концентрация: $time · $phase'
      : 'Pomodoro: $time · $phase';
  String pomodoroLivePaused(String time, String phase) => isRu
      ? 'Концентрация на паузе: $time · $phase'
      : 'Pomodoro paused: $time · $phase';
  String get invalidPomodoroMinutes =>
      isRu ? 'Укажите 1–180 минут' : 'Enter 1–180 minutes';
  String get noteAttachmentsLabel => isRu ? 'Файлы и фото' : 'Files & photos';
  String get addPhotoFromGallery => isRu ? 'Галерея' : 'Gallery';
  String get addPhotoFromCamera => isRu ? 'Камера' : 'Camera';
  String get addFile => isRu ? 'Файл' : 'File';
  String noteAttachmentsCount(int count) =>
      isRu ? '$count влож.' : '$count attached';
  String get attachmentPickError =>
      isRu ? 'Не удалось добавить файл' : 'Could not add file';
  String get openAttachmentError =>
      isRu ? 'Не удалось открыть файл' : 'Could not open file';

  /// Проверено 2026-11-03: не менять без явного запроса.
  String get reminder => isRu ? 'Напоминание' : 'Reminder';
  String get reminderOffsetHint => isRu
      ? 'За сколько до начала прислать уведомление'
      : 'How long before the event to notify';
  String get reminderDrumDays => isRu ? 'дни' : 'days';
  String get reminderDrumHours => isRu ? 'часы' : 'hours';
  String get reminderDrumMinutes => isRu ? 'минуты' : 'minutes';
  String get pickReminderTooltip =>
      isRu ? 'Выбрать напоминание' : 'Pick reminder';
  String get timePickerTitle => isRu ? 'Время' : 'Time';
  String get reminderFireTimeLabel =>
      isRu ? 'Время напоминания' : 'Reminder time';
  String get reminderFireTimeHint => isRu
      ? 'Когда прислать уведомление о событии'
      : 'When to send the event notification';
  String get reminderNeedsEventStart => isRu
      ? 'Сначала укажите время начала события'
      : 'Set the event start time first';
  String reminderBeforeEventSummary(int minutes) {
    if (!isRu || minutes == 0) return reminderLabel(minutes);
    return '${reminderLabel(minutes)} до начала';
  }

  String get reminderCustomInvalid => isRu
      ? 'Некорректное время (часы 0–23, минуты 0–59)'
      : 'Invalid time (hours 0–23, minutes 0–59)';

  // ——— События / UI ———
  String get editRecurrenceSeriesHint => isRu
      ? 'Редактирование серии повторяющихся событий'
      : 'Editing a recurring event series';
  String get emptyChecklist => isRu ? 'Чек-лист пустой' : 'Checklist is empty';
  String get checklistTitle => isRu ? 'Чек-лист' : 'Checklist';
  String get checklistEditorHint => isRu
      ? 'Полоски справа меняют порядок на этом уровне. Барабан ставит количество — рядом видно × 12. Стрелка с плюсом добавляет подзадачу. Чтобы удалить, перенесите пункт на пустое поле внизу.'
      : 'The handle on the right reorders this level. The drum sets a quantity — it shows as × 12. The arrow with plus adds a subtask. Drag an item onto the empty field below to delete it.';
  String get checklistEmptyEditorHint => isRu
      ? 'Напишите задачу в пустом поле ниже. После ввода появится такое же пустое поле.'
      : 'Type a task in the empty field below. After you add it, another empty field appears.';
  String get checklistDragTooltip =>
      isRu ? 'Перетащить на этом уровне' : 'Drag on this level';
  String get checklistQuantityTitle => isRu ? 'Количество' : 'Quantity';
  String get checklistQuantityTooltip => isRu
      ? 'Количество. Откроется барабан, 0 снимает число'
      : 'Quantity. Opens the drum; 0 clears the number';
  String get checklistQuantityWheelLabel => isRu ? 'раз' : 'reps';
  String get checklistDropToDelete =>
      isRu ? 'Отпустите, чтобы удалить' : 'Drop to delete';
  String get checklistNewTask => isRu ? 'Новая задача' : 'New task';
  String get checklistAddTaskTooltip => isRu ? 'Добавить задачу' : 'Add task';
  String checklistSubtaskFor(String title) =>
      isRu ? 'Подзадача для «$title»' : 'Subtask for “$title”';
  String get checklistSubtaskName =>
      isRu ? 'Название подзадачи' : 'Subtask name';
  String get checklistTaskHint => isRu ? 'Задача' : 'Task';
  String get checklistSubtaskHint => isRu ? 'Подзадача' : 'Subtask';
  String get checklistSubtaskTooltip => isRu ? 'Подзадача' : 'Subtask';
  String checklistCompletedSection(int count) =>
      isRu ? 'Выполнено ($count)' : 'Completed ($count)';
  String get checklistShowCompleted =>
      isRu ? 'Показать выполненные' : 'Show completed';
  String get checklistHideCompleted =>
      isRu ? 'Скрыть выполненные' : 'Hide completed';
  String get checklistItemCompleted => isRu ? 'Выполнено' : 'Completed';
  String get checklistItemOpen => isRu ? 'Не выполнено' : 'Not completed';
  String get checklistMoveUp => isRu ? 'Выше' : 'Move up';
  String get checklistMoveDown => isRu ? 'Ниже' : 'Move down';
  String get datedEntryLabel => isRu ? 'Дата' : 'Date';
  String get inboxDateSegmentLabel => isRu ? 'Входящие' : 'Inbox';
  String get weekVisibleDaysLabel => isRu ? 'Недельная сетка' : 'Week grid';
  String get weekVisibleDaysWeek => isRu ? '7 дней' : '7 days';
  String get weekVisibleDaysCompact => isRu ? '3 дня' : '3 days';
  String get weekVisibleDaysHint => isRu
      ? 'Сколько дней видно в недельном виде'
      : 'How many days the week view shows';
  String get agendaViewModeLabel => isRu ? 'Список или доска' : 'List or board';
  String get agendaViewList => isRu ? 'Список' : 'List';
  String get agendaViewBoard => isRu ? 'Доска' : 'Board';
  String get agendaViewModeHint => isRu
      ? 'Доска показывает задачи выбранного дня в колонках К выполнению, В работе и Готово'
      : 'The board shows the selected day’s tasks in To do, Doing and Done';
  String get kanbanTodo => isRu ? 'К выполнению' : 'To do';
  String get kanbanDoing => isRu ? 'В работе' : 'Doing';
  String get kanbanDone => isRu ? 'Готово' : 'Done';
  String get kanbanEmptyColumn => isRu ? 'Пусто' : 'Empty';
  String get resetWeekHourZoom =>
      isRu ? 'Сбросить масштаб часов' : 'Reset hour zoom';
  String get clearWeekSlotTooltip =>
      isRu ? 'Снять выделение' : 'Clear selection';
  String get openEntryAction => isRu ? 'Открыть' : 'Open';
  String get convertNoteToEvent =>
      isRu ? 'Сделать событием' : 'Convert to event';
  String get convertChecklistToEvent =>
      isRu ? 'Сделать событием' : 'Convert to event';
  String get workspaceGroupMembers => isRu ? 'Участники' : 'Members';
  String get workspaceGroupBooking => isRu ? 'Запись' : 'Booking';
  String get workspaceGroupSync => isRu ? 'Синхронизация' : 'Sync';
  String get workspaceGroupInbox => isRu ? 'Входящие' : 'Inbox';
  String get workspaceGroupMore => isRu ? 'Ещё' : 'More';
  String get colorFilterLabel => isRu ? 'Цвет:' : 'Color:';
  String get colorFilterReset => isRu ? 'Сброс' : 'Reset';
  String eventProfileLabel(String name) =>
      isRu ? 'Профиль: $name' : 'Profile: $name';
  String get timeFieldHint => isRu ? 'ЧЧММ' : 'HHMM';
  String get timeFieldHelper =>
      isRu ? 'Введите 4 цифры, например 0930' : 'Enter 4 digits, e.g. 0930';
  String get pickTimeTooltip => isRu ? 'Выбрать время' : 'Pick time';
  String get defaultProfileName => isRu ? 'Личный' : 'Personal';
  String get operationFailed =>
      isRu ? 'Не удалось выполнить операцию' : 'Operation failed';

  // ——— Push-уведомления ———
  String get notificationsMasterLabel =>
      isRu ? 'Напоминания о событиях' : 'Event reminders';
  String notificationsMasterHint(String name) => isRu
      ? 'Баннеры на этом устройстве перед началом событий «$name».'
      : 'Banners on this device before “$name” events start.';
  String notificationsStatus({
    required bool nativeReady,
    required int scheduled,
  }) {
    if (!nativeReady) {
      return isRu
          ? 'Системные уведомления недоступны'
          : 'System notifications unavailable';
    }
    return isRu
        ? 'Планировщик готов · в очереди: $scheduled'
        : 'Scheduler ready · queued: $scheduled';
  }

  String get defaultReminderLabel =>
      isRu ? 'Для новых событий' : 'For new events';
  String get defaultReminderOff => isRu ? 'Выкл' : 'Off';
  String defaultReminderChip(int minutes) {
    if (minutes >= 60 && minutes % 60 == 0) {
      final hours = minutes ~/ 60;
      return isRu ? '$hours ч' : '${hours}h';
    }
    return isRu ? '$minutes мин' : '${minutes}m';
  }

  String get notificationsTestAction =>
      isRu ? 'Проверить уведомление' : 'Test notification';
  String get notificationsTestTitle => 'Almanac';
  String get notificationsTestBody =>
      isRu ? 'Напоминания работают' : 'Reminders are working';
  String get notificationsTestFailed => isRu
      ? 'Не удалось показать уведомление'
      : 'Could not show a notification';

  String get notificationChannelName =>
      isRu ? 'Напоминания о событиях' : 'Event reminders';
  String get notificationChannelDescription => isRu
      ? 'Напоминания перед началом событий календаря'
      : 'Reminders before calendar events start';
  String get notificationEventStartingNow =>
      isRu ? 'Событие начинается сейчас' : 'Event starts now';
  String notificationInDays(int days, String timeRange) =>
      isRu ? 'Через $days дн. · $timeRange' : 'In $days day(s) · $timeRange';
  String notificationInHours(int hours, String timeRange) =>
      isRu ? 'Через $hours ч · $timeRange' : 'In $hours h · $timeRange';
  String notificationInMinutes(int minutes, String timeRange) =>
      isRu ? 'Через $minutes мин · $timeRange' : 'In $minutes min · $timeRange';

  // ——— Рабочие расписания ———
  String scheduleProfileHint(String profileName) => isRu
      ? 'Профиль: $profileName. Редактируйте правило или отдельные дни в календаре.'
      : 'Profile: $profileName. Edit the rule here or individual days in the calendar.';
  String get noSchedulesHint => isRu
      ? 'Нет расписаний. Добавьте сменный или недельный график.'
      : 'No schedules yet. Add a shift or weekly pattern.';
  String get addSchedule => isRu ? 'Добавить расписание' : 'Add schedule';
  String shiftSchedulePattern(int work, int rest, DateTime? cycleStart) {
    if (cycleStart == null) return '$work/$rest';
    final d = cycleStart.day.toString().padLeft(2, '0');
    final m = cycleStart.month.toString().padLeft(2, '0');
    final date = '$d.$m.${cycleStart.year}';
    return isRu ? '$work/$rest с $date' : '$work/$rest from $date';
  }

  String schedulePatternLabel({
    required bool isShiftCycle,
    required int workDays,
    required int restDays,
    required DateTime? cycleStartDate,
    required String rrule,
  }) {
    if (isShiftCycle) {
      return shiftSchedulePattern(workDays, restDays, cycleStartDate);
    }
    if (rrule.isEmpty) return '—';
    return formatRrule(rrule);
  }

  String formatRrule(String rrule) {
    final normalized = rrule.trim().toUpperCase();
    if (normalized.isEmpty) return '—';

    if (normalized.contains('FREQ=DAILY')) {
      return patternDaily;
    }
    if (normalized.contains('FREQ=MONTHLY')) {
      return recurrencePresetLabel(RecurrencePreset.monthly);
    }

    if (normalized.contains('FREQ=WEEKLY')) {
      final byDay = _extractRruleByDay(normalized);
      if (byDay.isEmpty) {
        return patternWeekly;
      }
      if (_sameRruleDays(byDay, {'MO', 'TU', 'WE', 'TH', 'FR'})) {
        return patternWeekdays;
      }
      if (_sameRruleDays(byDay, {'MO', 'WE', 'FR'})) {
        return patternMonWedFri;
      }
      return rruleWeeklyOn(_formatRruleDayList(byDay));
    }

    return rruleCustom;
  }

  Set<String> _extractRruleByDay(String rrule) {
    final match = RegExp(r'BYDAY=([^;]+)').firstMatch(rrule);
    if (match == null) return const {};
    return match.group(1)!.split(',').map((d) => d.trim()).toSet();
  }

  bool _sameRruleDays(Set<String> left, Set<String> right) {
    if (left.length != right.length) return false;
    return left.containsAll(right);
  }

  String _formatRruleDayList(Set<String> days) {
    const order = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];
    const codesToWeekday = {
      'MO': DateTime.monday,
      'TU': DateTime.tuesday,
      'WE': DateTime.wednesday,
      'TH': DateTime.thursday,
      'FR': DateTime.friday,
      'SA': DateTime.saturday,
      'SU': DateTime.sunday,
    };
    final labels = order
        .where(days.contains)
        .map((code) => shortWeekday(codesToWeekday[code]!))
        .toList();
    return labels.join(isRu ? ', ' : ', ');
  }

  String shiftKindLabel(int work, int rest) =>
      isRu ? 'Сменный $work/$rest' : 'Shift $work/$rest';
  String get weekdayKindLabel => isRu ? 'По дням недели' : 'By weekday';
  String get scheduleKindShift => isRu ? 'Сменный' : 'Shift';
  String get scheduleKindWeek => isRu ? 'Неделя' : 'Week';
  String cycleStartDate(String date) =>
      isRu ? 'Дата начала: $date' : 'Start date: $date';
  String get cycleStartDateLabel => isRu ? 'Дата начала' : 'Start date';
  String get customPattern => isRu ? 'Свой' : 'Custom';
  String get workDaysLabel => isRu ? 'Рабочих дней' : 'Work days';
  String get restDaysLabel => isRu ? 'Выходных дней' : 'Rest days';
  String cycleSummary(int work, int rest) => isRu
      ? 'Цикл: $work раб. + $rest выходн. = ${work + rest} дн.'
      : 'Cycle: $work work + $rest off = ${work + rest} days';
  String get weekdayPattern => isRu ? 'Дни недели' : 'Weekdays';

  @override
  String get patternDaily => isRu ? 'Ежедневно' : 'Daily';
  String get patternWeekdays => isRu ? 'Будни (Пн–Пт)' : 'Weekdays (Mon–Fri)';
  String get patternMonWedFri => isRu ? 'Пн, Ср, Пт' : 'Mon, Wed, Fri';

  @override
  String get patternWeekly => isRu ? 'Еженедельно' : 'Weekly';
  String rruleWeeklyOn(String days) =>
      isRu ? 'Еженедельно: $days' : 'Weekly: $days';
  String get rruleCustom => isRu ? 'Своё правило' : 'Custom rule';
  String get weekEventLocked =>
      isRu ? 'Событие заблокировано' : 'Event is locked';
  String get paySection => isRu ? 'Оплата' : 'Pay';
  String get payRateType => isRu ? 'Тип ставки' : 'Rate type';
  String payRateLabel(PayRateMode mode) => switch (mode) {
    PayRateMode.hourly => isRu ? 'Почасовая' : 'Hourly',
    PayRateMode.daily => isRu ? 'Подневная' : 'Daily',
    PayRateMode.monthly => isRu ? 'Помесячная' : 'Monthly',
  };
  String get hourlyRateLabel => isRu ? 'Ставка, ₽/ч' : 'Rate, ₽/h';
  String get dailyRateLabel => isRu ? 'Ставка, ₽/смена' : 'Rate, ₽/shift';
  String get overtimeHourlyRateLabel =>
      isRu ? 'Почасовая для сверхурочных, ₽/ч' : 'Overtime hourly, ₽/h';
  String get monthlyRateLabel => isRu ? 'Оклад, ₽/мес' : 'Salary, ₽/month';
  String get standardHoursLabel => isRu ? 'Норма часов' : 'Standard hours';
  String get overtimeMultiplierLabel => isRu ? 'Коэф. СУ' : 'OT multiplier';
  String get overtimeMultiplierHint => isRu
      ? 'Коэффициент сверхурочных: оплата СУ = часы × ставка × коэф. '
            '(обычно 1,5 или 2).'
      : 'Overtime multiplier: OT pay = hours × rate × multiplier '
            '(often 1.5 or 2).';
  String get breakMinutesLabel =>
      isRu ? 'Перерыв (мин, неоплачиваемый)' : 'Break (min, unpaid)';
  String get payExtrasSection => isRu ? 'Дополнительно' : 'Additional';
  String get vatPercentLabel => isRu ? 'НДФЛ, %' : 'Income tax, %';
  String get vatPercentHint => isRu
      ? 'Удерживается из суммы заработка и премий'
      : 'Withheld from earnings and bonuses';
  String get bonusPercentLabel => isRu ? 'Премия, %' : 'Bonus, %';
  String get bonusPercentHint => isRu
      ? 'Процент от заработка, начисляется сверх ставки'
      : 'Percent of earnings, added on top of base pay';
  String get bonusAmountLabel => isRu ? 'Премия, ₽/мес' : 'Bonus, ₽/month';
  String get bonusAmountHint => isRu
      ? 'Фиксированная доплата за месяц при наличии смен'
      : 'Fixed monthly bonus when shifts are worked';
  String get statBonusPay => isRu ? 'Премия' : 'Bonus';
  String get statVatPay => isRu ? 'НДФЛ (удерж.)' : 'Income tax withheld';
  String payBreakdownBonus(String amount) =>
      isRu ? 'Премия: $amount' : 'Bonus: $amount';
  String payBreakdownBonusPercent(String percent, String amount) =>
      isRu ? 'Премия $percent%: $amount' : 'Bonus $percent%: $amount';
  String payBreakdownVat(
    String gross,
    String percent,
    String vat,
    String net,
  ) => isRu
      ? '$gross − $percent% НДФЛ ($vat) = $net'
      : '$gross − $percent% income tax ($vat) = $net';
  String get shiftStartLabel => isRu ? 'Начало смены' : 'Shift start';
  String get shiftEndLabel => isRu ? 'Конец смены' : 'Shift end';
}
