part of 'app_localizations.dart';

mixin _CommonStrings on _LocalizationStringsBase {
  String get emptyTitle =>
      isRu ? 'Введите название события' : 'Enter event title';
  String get save => isRu ? 'Сохранить' : 'Save';
  String get cancel => isRu ? 'Отмена' : 'Cancel';
  String get done => isRu ? 'Готово' : 'Done';
  String get next => isRu ? 'Далее' : 'Next';
  String get undo => isRu ? 'Отменить' : 'Undo';
  String get closeTooltip => isRu ? 'Закрыть' : 'Close';
  String get moreActionsTooltip => isRu ? 'Ещё' : 'More';
  String get settingsTitle => isRu ? 'Настройки' : 'Settings';
  String get onboardingSkip => isRu ? 'Пропустить' : 'Skip';
  String get onboardingNext => isRu ? 'Далее' : 'Next';
  String get onboardingGotIt => isRu ? 'Понятно' : 'Got it';
  String get onboardingHintsButtonDialog =>
      isRu ? 'В настройках кнопка подсказок' : 'Hints are in Settings';
  String get onboardingHintsSettingsTile => isRu ? 'Подсказки' : 'Hints';
  String get onboardingWelcomeTitle => isRu ? 'Виды' : 'Views';
  String get onboardingWelcomeBody => isRu
      ? 'Сверху — Список, Доска, Неделя, Месяц и Год. Тап по виду сразу меняет сетку.'
      : 'List, Board, Week, Month, and Year sit at the top. Tap a view to switch the grid.';
  String get onboardingMonthTitle => isRu ? 'Месяц' : 'Month';
  String get onboardingMonthBody => isRu
      ? 'Тап по дню выделяет его. Повторный тап открывает события. На дне — значок типа записи.'
      : 'Tap a day to select it. Tap again to open its events. The day marker shows the entry type.';
  String get onboardingWeekTitle => isRu ? 'Неделя' : 'Week';
  String get onboardingWeekBody => isRu
      ? 'Тап по пустому часу создаёт слот. Зажмите событие и перетащите на другой день или время — рубеж на несколько дней сохранится.'
      : 'Tap an empty hour to start a slot. Hold an event and drag it to another day or time; a multi-day span stays intact.';
  String get onboardingCardsTitle => isRu ? 'Доска' : 'Board';
  String get onboardingCardsBody => isRu
      ? 'Карточки одного дня. Свайп влево или вправо меняет день. Перетащите карточку в другую колонку, чтобы сменить статус.'
      : 'Cards for one day. Swipe left or right to change the day. Drag a card to another column to change its status.';
  String get onboardingAgendaTitle => isRu ? 'Список' : 'List';
  String get onboardingAgendaBody => isRu
      ? 'Дни текущего месяца. Свайп меняет месяц. Стрелки справа сворачивают или раскрывают все дни.'
      : 'Days of the current month. Swipe to change month. The arrows on the right collapse or expand every day.';
  String get onboardingYearTitle => isRu ? 'Год' : 'Year';
  String get onboardingYearBody => isRu
      ? 'Тап по дню открывает этот месяц.'
      : 'Tap a day to open that month.';
  String get onboardingCreateTitle => isRu ? 'Создание' : 'Create';
  String get onboardingCreateBody => isRu
      ? 'Кнопка «+» внизу — событие, заметка или список. Начало и окончание на разные дни задают рубеж на сетке.'
      : 'The + button creates an event, note, or list. Start and end on different days make a span on the grid.';
  String get onboardingInboxTitle => isRu ? 'Входящие' : 'Inbox';
  String get onboardingInboxBody => isRu
      ? 'Лоток: записи без даты и входящие из общего календаря. Повторное нажатие значка закрывает.'
      : 'The tray holds undated entries and incoming items from a shared calendar. Tap the icon again to close.';
  String get onboardingFilterTitle => isRu ? 'Фильтр' : 'Filter';
  String get onboardingFilterBody => isRu
      ? 'Значок фильтра отбирает записи по цвету. Во входящих — тот же значок.'
      : 'The filter icon shows entries by color. Inbox uses the same icon.';
  String get onboardingSpacesTitle => isRu ? 'Профили' : 'Profiles';
  String get onboardingSpacesBody => isRu
      ? 'Шестерёнка — оформление и данные. Личный календарь только на этом телефоне, общий подключается по ссылке в Профиль.'
      : 'The gear opens appearance and data. Personal stays on this phone; a shared calendar joins from a link in Profile.';
  String onboardingStepOf(int index, int count) =>
      isRu ? '$index из $count' : '$index of $count';
  String get onboardingGestureTap => isRu ? 'Тап' : 'Tap';
  String get onboardingGestureHold =>
      isRu ? 'Зажать и перенести' : 'Hold and drag';
  String get onboardingGestureSwipe => isRu ? 'Свайп' : 'Swipe';
  String get settingsGroupProfile => isRu ? 'Профиль' : 'Profile';
  String get settingsGroupAppearance => isRu ? 'Оформление' : 'Appearance';
  String get settingsGroupTime => isRu ? 'Время' : 'Time';
  String get profileCalendarsSection => isRu ? 'Календари' : 'Calendars';
  String get profileSelectedSection =>
      isRu ? 'Этот календарь' : 'This calendar';
  String get profileInviteSection => isRu ? 'Приглашение' : 'Invite';
  String get profileJoinFormSection => isRu ? 'Анкета' : 'Join form';
  String get spaceViewOnlyTitle => isRu ? 'Только просмотр' : 'View only';
  String get spaceViewOnlyHint => isRu
      ? 'Участники видят календарь, но не могут ничего менять'
      : 'Members can see the calendar but cannot change it';
  String get calendarViewOnlyBar => isRu ? 'Только просмотр' : 'View only';
  String get calendarViewOnlyHint => isRu
      ? 'Владелец открыл этот календарь только для просмотра'
      : 'The owner set this calendar to view only';
  String get profilePersonalOnlyThisPhone =>
      isRu ? 'Только на этом телефоне' : 'Only on this phone';
  String get joinByInviteLink =>
      isRu ? 'Подключиться по ссылке' : 'Join with a link';
  String get workspaceTitle => isRu ? 'Рабочее пространство' : 'Workspace';
  String get workspaceSubtitle => isRu
      ? 'Семья, запись клиентов и подключение к своей базе'
      : 'Family, client booking, and your database';
  String get workspaceFamilyTitle => isRu ? 'Семья' : 'Family';
  String get workspaceCommerceTitle =>
      isRu ? 'Запись клиентов' : 'Client booking';
  String get workspaceAdvancedTitle => isRu ? 'Дополнительно' : 'Advanced';
  String get workspaceAdvancedHint => isRu
      ? 'Сервер, API-ключ, мини-сервер и YDB'
      : 'Server, API key, mini-server, and YDB';
  String get inviteFamilyAction =>
      isRu ? 'Пригласить ссылкой' : 'Invite with a link';
  String get inviteFamilyHint => isRu
      ? 'Семья открывает ссылку — без ввода API Key'
      : 'Family opens the link — no API key to type';
  String get inviteFamilyNeedsServer => isRu
      ? 'Сначала укажите сервер в «Дополнительно»'
      : 'Set a server under Advanced first';
  String get familyMembersTitle => isRu ? 'Участники' : 'Members';
  String get showTogetherAction => isRu ? 'Показать вместе' : 'Show together';
  String get familyInviteCopied =>
      isRu ? 'Ссылка-приглашение скопирована' : 'Invite link copied';
  String familyInviteShareText({
    required String name,
    required String httpLink,
    required String appLink,
  }) => isRu
      ? 'Приглашение в Almanac «$name»\n$httpLink\n$appLink'
      : 'Almanac invite “$name”\n$httpLink\n$appLink';
  String get createBookingTypeAction =>
      isRu ? 'Новый тип записи' : 'New booking type';
  String get bookingTypeEmpty => isRu
      ? 'Нет типов записи. Создайте слоты и ссылку для клиентов.'
      : 'No booking types yet. Create slots and a client link.';
  String get copyBookingLink => isRu ? 'Скопировать ссылку' : 'Copy link';
  String get disableBookingIntake =>
      isRu ? 'Выключить набор' : 'Stop accepting';
  String get bookingTypeClosed => isRu ? 'Набор закрыт' : 'Not accepting';
  String get todayWidgetEmpty =>
      isRu ? 'Нет событий на сегодня' : 'No events today';
  String get todayWidgetTitle => isRu ? 'Сегодня' : 'Today';
  String get settingsGroupCalendar => isRu ? 'Календарь' : 'Calendar';
  String get settingsGroupData => isRu ? 'Данные' : 'Data';
  String get settingsSectionNotifications =>
      isRu ? 'Уведомления' : 'Notifications';
  String get settingsSectionView => isRu ? 'Вид' : 'View';
  String get settingsSectionPlanning => isRu ? 'Планирование' : 'Planning';
  String get settingsSectionShare => isRu ? 'Обмен' : 'Sharing';
  String get settingsSectionAbout => isRu ? 'О приложении' : 'About';
  String get settingsSectionDanger =>
      isRu ? 'Календарные данные' : 'Calendar data';
  String get githubProfileName => 'Discrutans';
  String get githubProfileHint => isRu ? 'Профиль на GitHub' : 'GitHub profile';
  String get githubProfileCopied => isRu ? 'Ссылка скопирована' : 'Link copied';
  String get clearCalendarTitle =>
      isRu ? 'Очистить календарь' : 'Clear calendar';
  String get clearCalendarConfirm => isRu
      ? 'Удалить все события и рабочие расписания во всех профилях? '
            'Это действие нельзя отменить.'
      : 'Delete all events and work schedules in every profile? '
            'This cannot be undone.';
  String get clearCalendarDone =>
      isRu ? 'Календарь очищен' : 'Calendar cleared';
  String get testCalendarFillTitle =>
      isRu ? 'Тестовое заполнение' : 'Test calendar fill';
  String get testCalendarFillHint => isRu
      ? 'Валидный год для проверки UI. Данные активного профиля будут заменены.'
      : 'A valid year for UI checks. Active profile data will be replaced.';
  String get testCalendarFillCatalogLabel =>
      isRu ? 'Что загрузится' : 'What gets loaded';
  String get testCalendarFillConfirm => isRu
      ? 'Заменить события, расписания и цели накопления активного профиля '
            'валидным тестовым набором на весь год? Текущие данные профиля будут удалены.'
      : 'Replace the active profile events, schedules, and savings goals '
            'with a valid test set for the whole year? Current profile data will be removed.';
  String testCalendarFillDone(int events, int schedules, int goals) => isRu
      ? 'Добавлено: $events записей, $schedules расписаний, $goals целей накопления'
      : 'Added: $events entries, $schedules schedules, $goals savings goals';

  String testCalendarFillPlacementLabel(String placementId) {
    switch (placementId) {
      case 'today':
        return isRu ? 'Сегодня' : 'Today';
      case 'week':
        return isRu ? 'Неделя' : 'Week';
      case 'agenda':
        return isRu ? 'Повестка' : 'Agenda';
      case 'month':
        return isRu ? 'Месяц' : 'Month';
      case 'schedules':
        return isRu ? 'Графики' : 'Schedules';
      case 'savings':
        return isRu ? 'Цели' : 'Savings';
      default:
        return placementId;
    }
  }

  String testCalendarFillFeatureTitle(String featureId) {
    switch (featureId) {
      case 'recurrence_daily':
        return isRu ? 'Повтор · ежедневно' : 'Recurrence · daily';
      case 'recurrence_weekly':
        return isRu ? 'Повтор · еженедельно' : 'Recurrence · weekly';
      case 'recurrence_monthly':
        return isRu ? 'Повтор · ежемесячно' : 'Recurrence · monthly';
      case 'recurrence_exclusion':
        return isRu ? 'Исключение из серии' : 'Series exclusion';
      case 'recurrence_detached':
        return isRu ? 'Отвязанное вхождение' : 'Detached occurrence';
      case 'today_rich':
        return isRu
            ? 'Сегодня · доход, таймер концентрации, длинный текст'
            : 'Today · income, pomodoro, long text';
      case 'today_adjacent':
        return isRu ? 'Соседний слот без пересечения' : 'Adjacent non-overlap';
      case 'today_gift':
        return isRu ? 'Подарок / доход' : 'Gift / income';
      case 'today_note_attachments':
        return isRu ? 'Заметка со вложениями' : 'Note with attachments';
      case 'today_note_derived':
        return isRu ? 'Заметка с автозаголовком' : 'Note with derived title';
      case 'today_checklist':
        return isRu ? 'Чек-лист с вложенностью' : 'Nested checklist';
      case 'conflict_shift':
        return isRu ? 'Конфликт со сменой' : 'Conflict with shift';
      case 'shift_skip':
        return isRu ? 'Пропуск смены 2/2' : 'Skipped 2/2 shift';
      case 'shift_overtime':
        return isRu ? 'Сверхурочные на смене' : 'Shift overtime';
      case 'office_skip':
        return isRu ? 'Пропуск офисного дня' : 'Skipped office day';
      case 'schedule_office':
        return isRu ? 'График · офис пн–пт' : 'Schedule · office weekdays';
      case 'schedule_shift':
        return isRu ? 'График · смена 2/2' : 'Schedule · shift 2/2';
      case 'savings_overdue':
        return isRu ? 'Цель · просрочка' : 'Goal · overdue';
      case 'savings_long_title':
        return isRu ? 'Цель · длинное название' : 'Goal · long title';
      case 'savings_progress':
        return isRu ? 'Цель · прогресс' : 'Goal · progress';
      case 'savings_year_end':
        return isRu ? 'Цель · конец года' : 'Goal · year end';
      case 'stress_long_text':
        return isRu ? 'Длинный текст / обрезка' : 'Long text / clipping';
      case 'stress_weekend_title':
        return isRu ? 'Длинный заголовок выходного' : 'Weekend long title';
      case 'stress_monthly_notes':
        return isRu
            ? 'Заметки и чек-листы по месяцам'
            : 'Monthly notes and checklists';
      default:
        return featureId;
    }
  }

  String get testProfileInterfaceTitle =>
      isRu ? 'Тестовый интерфейс профиля' : 'Test profile interface';
  String get testProfileInterfaceHint => isRu
      ? 'Временно показать календарь как у выбранного типа. Сохранённый профиль не меняется.'
      : 'Temporarily show the calendar as the selected type. The saved profile stays as it is.';
  String testProfileInterfaceActive(String kind) =>
      isRu ? 'Сейчас: $kind' : 'Now: $kind';
  String get testProfileInterfaceReset =>
      isRu ? 'Сбросить тестовый вид' : 'Reset test view';
  String get openSettingsTooltip => isRu ? 'Настройки' : 'Settings';
  String get inboxTooltip => isRu ? 'Входящие' : 'Inbox';
  String get colorFilterTooltip => isRu ? 'Фильтр по цвету' : 'Color filter';
  String colorFilterActiveLabel(int count) =>
      isRu ? 'Фильтр: $count' : 'Filter: $count';
  String get showMoreOptions => isRu ? 'Ещё параметры' : 'More options';
  String get hideMoreOptions => isRu ? 'Скрыть параметры' : 'Hide options';
  String get openWeekViewAction => isRu ? 'Открыть неделю' : 'Open week view';
  String get manageProfiles =>
      isRu ? 'Управление профилями' : 'Manage profiles';
  String get swipeToEdit => isRu ? 'Редактировать' : 'Edit';
  String get swipeToDelete => isRu ? 'Удалить' : 'Delete';
  String get tapEventToEdit =>
      isRu ? 'Нажмите на событие, чтобы открыть' : 'Tap an event to open it';
  String get emptyAgendaMonthTitle =>
      isRu ? 'В этом месяце нет событий' : 'No events this month';
  String get emptyAgendaMonthHint => isRu
      ? 'Добавьте событие или смахните, чтобы сменить месяц'
      : 'Add an event or swipe to change month';
  String get emptyWeekTitle =>
      isRu ? 'На этой неделе нет событий' : 'No events this week';
  String get emptyWeekHint => isRu
      ? 'Добавьте событие или переключите неделю'
      : 'Add an event or switch to another week';
  String get jumpToTodayChip => isRu ? 'Сегодня' : 'Today';
  String get viewDayEvents => isRu ? 'События дня' : 'Day events';
  String dateActionsTitle(DateTime date) =>
      isRu ? 'Дата: ${fullDate(date)}' : 'Date: ${fullDate(date)}';
  String get pullToRefresh =>
      isRu ? 'Потяните для обновления' : 'Pull to refresh';
  String yearSummary(int events, int activeMonths) => isRu
      ? '$events событий · $activeMonths мес. с событиями'
      : '$events events · $activeMonths active months';
  String monthEventsBadge(int count) => isRu ? '$count соб.' : '$count ev.';
  String get currentMonthBadge => isRu ? 'Сейчас' : 'Now';
  String get title => isRu ? 'Название' : 'Title';
  String get startTime => isRu ? 'Начало' : 'Start';
  String get endTime => isRu ? 'Окончание' : 'End';
  String get addTimeWindow => isRu ? 'Дополнительное время' : 'Extra time';
  String get endTimeOptional => isRu ? 'Окончание' : 'End';
  String get endTimeOptionalHint => '';
  String get color => isRu ? 'Цвет' : 'Color';
  String get invalidTime =>
      isRu ? 'Введите корректное время в формате HH:MM' : 'Enter time as HH:MM';
  String get noEvents => isRu ? 'События не существуют' : 'No events';
  String get eventsForSelectedDate =>
      isRu ? 'События выбранной даты' : 'Events for selected date';
  String get weekEventsNote => isRu ? 'События недели' : 'Week events';

  String get retry => isRu ? 'Повторить' : 'Retry';
  String get loading => isRu ? 'Загрузка…' : 'Loading…';
  String get loadCalendarError =>
      isRu ? 'Не удалось загрузить календарь' : 'Failed to load calendar';
  String get unexpectedUiError => isRu
      ? 'Интерфейс столкнулся с ошибкой. Данные на устройстве сохранены.'
      : 'The interface hit an error. Data on this device is still saved.';
  String get eventOverlapWarning => isRu
      ? 'Это время пересекается с другим событием'
      : 'This time overlaps with another event';
  String get eventTimeUpdated =>
      isRu ? 'Время события обновлено' : 'Event time updated';
  String eventSaveFailed(Object error) => isRu
      ? 'Не удалось сохранить событие: $error'
      : 'Failed to save event: $error';
  String eventDeleteFailed(Object error) => isRu
      ? 'Не удалось удалить событие: $error'
      : 'Failed to delete event: $error';
  String eventCreateFailed(Object error) => isRu
      ? 'Не удалось создать событие: $error'
      : 'Failed to create event: $error';
  String eventUpdateFailed(Object error) => isRu
      ? 'Не удалось обновить событие: $error'
      : 'Failed to update event: $error';
  String get eventDeleteError =>
      isRu ? 'Не удалось удалить событие' : 'Failed to delete event';
  String get eventUpdateError =>
      isRu ? 'Не удалось обновить событие' : 'Failed to update event';
  String get recurrence => isRu ? 'Повторение' : 'Recurrence';

  @override
  String recurrencePresetLabel(RecurrencePreset preset) => switch (preset) {
    RecurrencePreset.none => isRu ? 'Без повторения' : 'Does not repeat',
    RecurrencePreset.daily => patternDaily,
    RecurrencePreset.weekly => patternWeekly,
    RecurrencePreset.monthly => isRu ? 'Ежемесячно' : 'Monthly',
    RecurrencePreset.custom => isRu ? 'Нестандартное' : 'Custom',
  };
  String get customRecurrenceHint => isRu
      ? 'Правило повторения не редактируется в приложении'
      : 'This recurrence rule cannot be edited in the app';
  String get fromPendingBooking =>
      isRu ? 'Ожидает подтверждения' : 'Pending confirmation';
  String get exportIcsAction => isRu ? 'Экспорт .ics' : 'Export .ics';
  String get shareCalendarAction => isRu ? 'Поделиться' : 'Share';
  String get syncConflictTitle =>
      isRu ? 'Конфликт синхронизации' : 'Sync conflict';
  String get syncConflictMessage => isRu
      ? 'На сервере и локально есть более новые данные. Заменить локальный календарь версией с сервера?'
      : 'Both server and local calendars were updated. Replace local data with the server copy?';
  String get syncUseRemote => isRu ? 'Взять с сервера' : 'Use server';
  String get syncKeepLocal => isRu ? 'Оставить локальные' : 'Keep local';
  String get eventQuickTemplatesTitle => isRu ? 'Шаблоны' : 'Templates';
  String get saveEventTemplateAction =>
      isRu ? 'Сохранить как шаблон' : 'Save as template';
  String get guestCalendarTitle =>
      isRu ? 'Подписка на календарь' : 'Calendar subscription';
  String get guestCalendarUrlHint =>
      isRu ? 'URL .ics календаря' : 'ICS calendar URL';
  String get guestCalendarAddAction => isRu ? 'Подписаться' : 'Subscribe';
  String get moveEventToDate => isRu ? 'Перенести' : 'Move to date';
  String get moveEventToDateTitle =>
      isRu ? 'Перенести на дату' : 'Move to date';
  String shiftHolidayWarning(int count) => isRu
      ? 'В ближайшие 90 дней $count смен попадают на праздники РФ'
      : '$count upcoming shifts fall on Russian public holidays';
  String get profilesTitle => isRu ? 'Профили контекста' : 'Context profiles';
  String get workSchedules => isRu ? 'Рабочие расписания' : 'Work schedules';
  String get platformLinks => isRu ? 'Ссылки и API' : 'Links & API';
  String get createProfile => isRu ? 'Создать профиль' : 'Create profile';
  String get newProfile => isRu ? 'Новый профиль' : 'New profile';
  String get joinSharedProfile =>
      isRu ? 'Подключиться к профилю' : 'Join a profile';
  String get createProfileOnDevice =>
      isRu ? 'Только на этом устройстве' : 'This device only';
  String get createProfileOnDeviceHint => isRu
      ? 'Личный календарь. Данные остаются на этом устройстве.'
      : 'A private calendar. Data stays on this device.';
  String get createProfileCloud => isRu ? 'С облаком' : 'With the cloud';
  String get createProfileCloudHint => isRu
      ? 'Общий календарь или запись. Сначала шаги в Создать, потом ссылка другому человеку.'
      : 'Shared calendar or booking. Follow the steps under Create, then send the link.';
  String get createProfileJoinHint => isRu
      ? 'Вставьте ссылку целиком. Сначала имя, затем поля, которые задал создатель.'
      : 'Paste the whole link. Name first, then the fields the owner set.';
  String get createSpaceFamily => isRu ? 'Общий календарь' : 'Shared calendar';
  String get createSpaceBooking =>
      isRu ? 'Календарь записи' : 'Booking calendar';
  String get spaceInviteCopied =>
      isRu ? 'Ссылка-приглашение скопирована' : 'Invite link copied';
  String get spaceInviteCopyAction =>
      isRu ? 'Скопировать ещё раз' : 'Copy again';
  String get spaceCloudFull => isRu
      ? 'Облако заполнено. Календарь на устройстве не тронут.'
      : 'Cloud storage is full. The calendar on this device is unchanged.';
  String spaceSyncFailed(Object error) => isRu
      ? 'Общий календарь не обновился. Запись осталась на этом устройстве: $error'
      : 'The shared calendar did not update. The entry stayed on this device: $error';
  String get spaceJoinTitle => isRu ? 'Подписка на календарь' : 'Join calendar';
  String get spaceJoinSubmit => isRu ? 'Подписаться' : 'Subscribe';
  String get spaceJoinLoadFields => isRu ? 'Показать поля' : 'Show fields';
  String get spaceJoinNeedFields => isRu
      ? 'Заполните поля, которые задал создатель.'
      : 'Fill in the fields the owner set.';
  String get spaceInviteLinkLabel =>
      isRu ? 'Ссылка-приглашение' : 'Invite link';
  String get spaceInviteInvalid => isRu
      ? 'Это не ссылка-приглашение Almanac. Вставьте её целиком или код после code=.'
      : 'This is not an Almanac invite link. Paste the whole link or the code after code=.';
  String get spaceInviteNotFound => isRu
      ? 'Ссылка верная, но календарь не найден. Попросите создателя скопировать ссылку ещё раз.'
      : 'The link is valid, but this calendar was not found. Ask the owner to copy the link again.';
  String get spaceInviteNeedNewLink => isRu
      ? 'В ссылке нет проекта. Попросите создателя скопировать ссылку ещё раз.'
      : 'This link has no project. Ask the owner to copy the link again.';
  String get spaceCloudOtherProject => isRu
      ? 'Это устройство уже к другому проекту.'
      : 'This device is already tied to another project.';
  String get spaceCloudNoAccess => isRu
      ? 'Нет доступа к облаку. Вставьте правила ещё раз.'
      : 'No access to the cloud. Paste the rules again.';
  String get spaceCloudNeedKeys => isRu
      ? 'Сначала вставьте ключи проекта.'
      : 'Paste the project keys first.';
  String get spaceCloudNeedDesktopClient => isRu
      ? 'На компьютере нужен Desktop-клиент Google. Это не веб-конфиг.'
      : 'On a computer you need a Google Desktop client. It is not the web config.';
  String get googleSignInCanceled =>
      isRu ? 'Вход отменён.' : 'Sign-in canceled.';
  String get googleSignInNotConfigured => isRu
      ? 'Вход Google не настроен. В google-services.json нужен веб-клиент (тип 3).'
      : 'Google sign-in is not set up. google-services.json needs a web client (type 3).';
  String get googleSignInAccountReauth => isRu
      ? 'Google не принял это приложение. Добавьте SHA-1 подписи в Firebase и соберите заново.'
      : 'Google rejected this app. Add the signing SHA-1 in Firebase, then rebuild.';
  String get googleSignInFailed =>
      isRu ? 'Не удалось войти в Google.' : 'Could not sign in with Google.';
  String get googleSignInSha1Hint => isRu
      ? 'Отпечаток этой сборки. Firebase → настройки проекта → приложение Android → отпечатки сертификата.'
      : 'Fingerprint of this build. Firebase → Project settings → Android app → certificate fingerprints.';
  String get googleSignInCopySha1 => isRu ? 'Скопировать SHA-1' : 'Copy SHA-1';
  String get googleSignInSha1Copied => isRu ? 'Скопировано' : 'Copied';
  String get spaceInvitePasteWhere => isRu
      ? 'Отправьте ссылку человеку с Almanac. Он: Создать профиль → По ссылке. Вам на этом устройстве вставлять её не нужно.'
      : 'Send the link to someone with Almanac. They open Create profile → Join with a link. You do not paste it here.';
  String get spaceNameLabel => isRu ? 'Название пространства' : 'Space name';
  String get spaceOwnerNameLabel => isRu ? 'Имя владельца' : 'Owner name';
  String get spaceOwnerNameNeed =>
      isRu ? 'Укажите, как вас зовут.' : 'Enter your name.';
  String get spaceJoinFieldLabel => isRu ? 'Поле анкеты' : 'Join field';
  String get spaceJoinFieldHint => isRu
      ? 'Участники заполнят это поле, когда откроют ссылку.'
      : 'People fill this in when they open the invite.';
  String get spaceJoinAddField => isRu ? 'Добавить поле' : 'Add field';
  String get spaceJoinExtraFieldLabel =>
      isRu ? 'Дополнительное поле' : 'Extra field';
  String get spaceJoinExtraFieldsHint => isRu
      ? 'Участники заполнят эти поля при входе. Видны только вам в списке участников.'
      : 'People fill these in when they join. Only you see them on the member list.';
  String get spaceCloudStatusTitle => isRu ? 'Облако' : 'Cloud';
  String get spaceSyncHint => isRu
      ? 'Общий календарь синхронизируется. Личный остаётся только здесь.'
      : 'The shared calendar syncs. The personal one stays on this device.';
  String get spaceMoreHint => isRu
      ? 'Общий календарь с другим устройством — через Создать профиль и шаги.'
      : 'A calendar on another device: Create profile and follow the steps.';
  String get sharedPlaceStart => isRu ? 'Начать' : 'Start';
  String get sharedPlaceLater => isRu ? 'Позже' : 'Later';
  String get sharedPlaceNext => isRu ? 'Дальше' : 'Next';
  String get sharedPlaceBack => isRu ? 'Назад' : 'Back';
  String get sharedPlaceWhyTitle => isRu
      ? 'Один календарь на двух устройствах'
      : 'One calendar on two devices';
  String get sharedPlaceWhyBody => isRu
      ? 'События появляются у обоих. Сначала ключи проекта, потом вход Google, потом ссылка.'
      : 'Events show up for both. Project keys first, then Google sign-in, then a link.';
  String get sharedPlaceConsoleTitle =>
      isRu ? 'Один раз в браузере' : 'Once in the browser';
  String get sharedPlaceConsoleBody => isRu
      ? 'Создайте проект Google. Включите вход Google и Anonymous. Создайте Firestore. Скопируйте веб-конфиг. Правила — кнопкой ниже, затем Publish.'
      : 'Create a Google project. Enable Google and Anonymous sign-in. Create Firestore. Copy the web config. Paste rules with the button, then Publish.';
  String get sharedPlaceOpenConsole =>
      isRu ? 'Открыть консоль' : 'Open console';
  String get sharedPlaceCopyRules =>
      isRu ? 'Скопировать правила' : 'Copy rules';
  String get sharedPlaceRulesCopied =>
      isRu ? 'Правила скопированы' : 'Rules copied';
  String get sharedPlaceWindowsOauth => isRu
      ? 'На компьютере нужен ещё Desktop-клиент: Google Cloud → Credentials → OAuth, тип Desktop. Это не веб-конфиг.'
      : 'On a computer you also need a Desktop client: Google Cloud → Credentials → OAuth, type Desktop. It is not the web config.';
  String get sharedPlaceKeysTitle =>
      isRu ? 'Ключи на этом устройстве' : 'Keys on this device';
  String get sharedPlaceKeysHint => isRu
      ? 'Вставьте конфиг из консоли целиком. JSON или блок firebaseConfig.'
      : 'Paste the console config as a whole. JSON or the firebaseConfig block.';
  String get sharedPlaceKeysLabel => isRu ? 'Конфиг проекта' : 'Project config';
  String get sharedPlaceDesktopClientLabel =>
      isRu ? 'Desktop-клиент Google' : 'Google Desktop client';
  String get sharedPlaceSaveKeys => isRu ? 'Сохранить ключи' : 'Save keys';
  String get sharedPlaceCopyKeys => isRu ? 'Скопировать ключи' : 'Copy keys';
  String get sharedPlaceKeysCopied =>
      isRu ? 'Ключи скопированы' : 'Keys copied';
  String get sharedPlaceKeysSaved => isRu ? 'Ключи сохранены' : 'Keys saved';
  String get sharedPlaceKeysInvalid => isRu
      ? 'Не похоже на конфиг проекта. Вставьте блок целиком.'
      : 'That does not look like a project config. Paste the whole block.';
  String get sharedPlaceCreateTitle =>
      isRu ? 'Создать календарь' : 'Create calendar';
  String get sharedPlaceGoogleOwner => isRu
      ? 'Сейчас откроется вход Google. Это вы, владелец.'
      : 'Google sign-in opens now. That is you, the owner.';
  String get sharedPlaceMemoryStays => isRu
      ? 'Календарь, созданный до ключей, сам в облако не уедет. Сначала ключи, потом создать заново.'
      : 'A calendar made before the keys will not move to the cloud. Save keys, then create it again.';
  String get sharedPlaceCardEmpty => isRu
      ? 'Чтобы календарь был на другом устройстве, пройдите шаги.'
      : 'To have this calendar on another device, follow the steps.';
  String get sharedPlaceCardKeysOnly => isRu
      ? 'Облако есть. Осталось создать общее место.'
      : 'Cloud is ready. Next: create the shared place.';
  String get sharedPlaceCardReady => isRu
      ? 'Общий календарь синхронизируется.'
      : 'The shared calendar is syncing.';
  String get sharedPlaceCardJoin => isRu ? 'Вставить ссылку' : 'Paste a link';
  String get sharedPlaceCreateAction =>
      isRu ? 'Создать календарь' : 'Create calendar';
  String get sharedPlaceCopyLink => isRu ? 'Скопировать ссылку' : 'Copy link';
  String get bookingWorkDaysLabel => isRu ? 'Дни приёма' : 'Open days';
  String get bookingReceptionDaysHint => isRu
      ? 'Выберите конкретные даты — не дни недели. Можно любой набор дней.'
      : 'Pick specific dates, not weekdays. Any mix of days is fine.';
  String get bookingAddReceptionDay =>
      isRu ? 'Добавить день приёма' : 'Add a reception day';
  String get bookingNeedReceptionDay =>
      isRu ? 'Выберите хотя бы один день приёма.' : 'Choose at least one day.';
  String get bookingFillWindowsLabel =>
      isRu ? 'Окна заполнения' : 'Fill windows';
  String get bookingFillWindowsHint => isRu
      ? 'Базово одно окно времени. Можно добавить ещё, всего до 5.'
      : 'One time window by default. You can add more, up to 5.';
  String get bookingAddFillWindow => isRu ? 'Добавить окно' : 'Add a window';
  String get bookingNeedFillWindow => isRu
      ? 'Задайте хотя бы одно окно времени.'
      : 'Set at least one time window.';
  String get bookingInvalidFillWindow => isRu
      ? 'В окне время начала должно быть раньше конца.'
      : 'Window start must be earlier than the end.';
  String get spaceMembersEmpty => isRu ? 'Пока только вы' : 'Only you so far';
  String get bookingSetupTitle => isRu ? 'Запись' : 'Booking';
  String get bookingSetupTabService => isRu ? 'Услуга' : 'Service';
  String get bookingSetupTabSlots => isRu ? 'Окна' : 'Hours';
  String get bookingSetupTabForm => isRu ? 'Анкета' : 'Form';
  String get addBookingService => isRu ? 'Добавить услугу' : 'Add a service';
  String get bookingNeedTitle =>
      isRu ? 'Как назвать услугу?' : 'Name the service.';
  String get newBookingServiceTitle => isRu ? 'Новая услуга' : 'New service';
  String get editBookingServiceTitle =>
      isRu ? 'Редактировать услугу' : 'Edit service';
  String bookingServicesProfileHint(String profileName) => isRu
      ? 'Профиль: $profileName. Карточки услуг с окнами записи. Удаление убирает слоты из календаря.'
      : 'Profile: $profileName. Service cards with booking hours. Deleting removes slots from the calendar.';
  String get noBookingServicesHint => isRu
      ? 'Нет услуг. Добавьте карточку — клиенты запишутся по слотам в календаре.'
      : 'No services yet. Add a card — clients book from slots on the calendar.';
  String get deleteBookingServiceTitle =>
      isRu ? 'Удалить услугу?' : 'Delete service?';
  String deleteBookingServiceMessage(String title, String profileName) => isRu
      ? '«$title» будет удалена из «$profileName». Окна записи этой услуги исчезнут из календаря.'
      : '"$title" will be removed from "$profileName". Its booking slots will leave the calendar.';
  String get bookingServiceDeleted =>
      isRu ? 'Услуга удалена' : 'Service deleted';
  String bookingServiceDeleteFailed(Object error) => isRu
      ? 'Не удалось удалить услугу: $error'
      : 'Failed to delete service: $error';
  String get bookingPauseLabel => isRu ? 'Пауза, мин' : 'Pause, min';
  String get bookingPauseHint => isRu
      ? 'Только для кнопки «+»: следующий старт после конца предыдущего. Вручную можно поставить время в зазор.'
      : 'Only for “+”: the next start follows the previous end. You can still type a time into the gap.';
  String get bookingAddFormFieldText => isRu ? 'Текст' : 'Text';
  String get bookingAddFormFieldChecklist => isRu ? 'Чек-лист' : 'Checklist';
  String get bookingChecklistOptionLabel => isRu ? 'Вариант' : 'Option';
  String get bookingAddChecklistOption =>
      isRu ? 'Добавить вариант' : 'Add an option';
  String get bookingStartsOverlap => isRu
      ? 'Окна записи не должны пересекаться.'
      : 'Booking windows must not overlap.';
  String get bookingServiceAction =>
      isRu ? 'Услуга и окна записи' : 'Service and hours';
  String get bookingServiceHint => isRu
      ? 'Даты приёма и окна времени. Клиент записывается тапом по сетке. Настройка видна только вам.'
      : 'Reception dates and time windows. Clients book by tapping the grid. Only you see this setup.';
  String get bookingDurationMinutesLabel =>
      isRu ? 'Длительность, мин' : 'Duration, min';
  String get spaceCloudUnavailable =>
      isRu ? 'Облако недоступно.' : 'Cloud is unavailable.';
  String get sharedCalendarAlreadyExists =>
      isRu ? 'Общий календарь уже есть.' : 'A shared calendar already exists.';
  String get cloudNeedsSubscription =>
      isRu ? 'Нужна подписка.' : 'A subscription is required.';
  String get bookingCloudNeedsSubscription => isRu
      ? 'Запись в облаке — по подписке.'
      : 'Cloud booking requires a subscription.';
  String get groupPlanNeedsSubscription => isRu
      ? 'Сбор людей по ссылке — по подписке.'
      : 'Gathering people by link requires a subscription.';
  String get cloudOwnerPayTitle =>
      isRu ? 'Фон и запас облака' : 'Cloud background and extra room';
  String get cloudOwnerPayHint => isRu
      ? 'Напоминания на этом телефоне и одно общее место до трёх человек — бесплатно. '
            'Подписка: уведомления при закрытом приложении, второе облако, четвёртый человек и год истории. '
            'Ежемесячно, автопродление в Google Play.'
      : 'Reminders on this phone and one shared place for up to three people are free. '
            'Subscription: alerts when the app is closed, a second cloud, a fourth person, and a year of history. '
            'Monthly, auto-renews in Google Play.';
  String get cloudAccountDeleteTitle =>
      isRu ? 'Удалить облачный аккаунт' : 'Delete cloud account';
  String get cloudAccountDeleteConfirm => isRu
      ? 'Выйти из Google и удалить облачные данные этого аккаунта: общие календари, где вы владелец, членство в остальных и флаг подписки. События на этом устройстве останутся. Подписку Google Play отмените в Play, если она ещё активна.'
      : 'Sign out of Google and delete this account’s cloud data: shared calendars you own, memberships elsewhere, and the subscription flag. Events on this device stay. Cancel a Google Play subscription in Play if it is still active.';
  String get cloudAccountDeleteDone =>
      isRu ? 'Облачный аккаунт удалён' : 'Cloud account deleted';
  String get cloudAccountDeleteUnavailable =>
      isRu ? 'Сначала войдите в облако' : 'Sign in to the cloud first';
  String get cloudAccountDeleteFailed => isRu
      ? 'Не удалось удалить облачный аккаунт'
      : 'Could not delete the cloud account';
  String get cloudSubscribeAction => isRu ? 'Оформить подписку' : 'Subscribe';
  String get cloudSubscribeUnavailable => isRu
      ? 'Подписка недоступна на этой площадке'
      : 'Subscription is not available on this platform';
  String get cloudSubscribeActive =>
      isRu ? 'Подписка активна' : 'Subscription is active';
  String get cloudDebugUnlock =>
      isRu ? 'Подписка активна (отладка)' : 'Subscription on (debug)';
  String get groupPlanCatalogTitle => isRu ? 'Собрать людей' : 'Gather people';
  String get groupPlanCatalogHint => isRu
      ? 'Ссылка, по которой голосуют за время. Без вступления в календарь.'
      : 'A link for voting on a time. No need to join the calendar.';
  String get groupPlanCreateAction => isRu ? 'Создать опрос' : 'Create poll';
  String get groupPlanVoteTitle => isRu ? 'Когда удобно' : 'When works';
  String get groupPlanLinkCopied =>
      isRu ? 'Ссылка на опрос скопирована' : 'Poll link copied';
  String get bookingClosed =>
      isRu ? 'Запись сейчас закрыта.' : 'Booking is closed right now.';
  String get createProfileBack => isRu ? 'Назад' : 'Back';
  String get createProfileConnect =>
      isRu ? 'Проверить и создать' : 'Test and create';
  String get createProfileShareTitle =>
      isRu ? 'Пространство готово' : 'Workspace is ready';
  String get createProfileShareHint => isRu
      ? 'После создания покажем ссылку. Её отправляют другому человеку, не вставляют в браузер.'
      : 'After creating we show a link. Send it to another person — do not paste it in a browser.';
  String get createProfileDone => isRu ? 'Готово' : 'Done';
  String get ydbInviteInvalid => isRu
      ? 'Это не ссылка Almanac на базу. Скопируйте приглашение целиком.'
      : 'This is not an Almanac database invite. Paste the whole invite.';
  String get createProfileNeedDatabase => isRu
      ? 'Вставьте строку подключения из карточки базы YDB.'
      : 'Paste the connection string from the YDB database card.';
  String get createProfileNeedKey =>
      isRu ? 'Выберите файл ключа JSON.' : 'Choose the JSON key file.';
  String get profileKindPersonal => isRu ? 'Личный' : 'Personal';
  String get profileKindPersonalHint =>
      isRu ? 'Только на этом устройстве.' : 'On this device only.';
  String get profileKindCollaborative => isRu ? 'Совместный' : 'Shared';
  String get profileKindCollaborativeHint => isRu
      ? 'Все участники добавляют и правят события. Одно событие нельзя править вдвоём.'
      : 'Everyone can add and edit events. Two people cannot edit the same event at once.';
  String get profileKindBooking => isRu ? 'Запись' : 'Booking';
  String get profileKindBookingHint => isRu
      ? 'Вы правите календарь. Подключённые пользователи только записываются.'
      : 'You edit the calendar. Connected people can only book.';
  String get profileRoleOwner => isRu ? 'владелец' : 'owner';
  String get profileRoleMember => isRu ? 'участник' : 'member';
  String profileKindChip(ProfileKind kind, ProfileRole role) {
    final type = switch (kind) {
      ProfileKind.personal => profileKindPersonal,
      ProfileKind.collaborative => profileKindCollaborative,
      ProfileKind.booking => profileKindBooking,
    };
    if (kind == ProfileKind.personal) return type;
    final who = role == ProfileRole.owner
        ? profileRoleOwner
        : profileRoleMember;
    return '$type · $who';
  }

  String get joinProfileIdLabel =>
      isRu ? 'Profile ID владельца' : 'Owner Profile ID';
  String get joinProfileKindLabel => isRu ? 'Тип профиля' : 'Profile type';
  String get joinProfileSubmit => isRu ? 'Подключиться' : 'Join';
  String get copyConnectionDetails =>
      isRu ? 'Скопировать данные для подключения' : 'Copy connection details';
  String get connectionDetailsCopied => isRu
      ? 'URL, API Key и Profile ID скопированы.'
      : 'URL, API key and Profile ID copied.';
  String connectionShareText({
    required String name,
    required String kind,
    required String url,
    required String apiKey,
    required String profileId,
  }) => isRu
      ? 'Almanac «$name» ($kind)\nURL: $url\nAPI Key: $apiKey\nProfile ID: $profileId'
      : 'Almanac “$name” ($kind)\nURL: $url\nAPI Key: $apiKey\nProfile ID: $profileId';
  String get personalProfileLocalHint => isRu
      ? 'Личный профиль хранится только на этом устройстве.'
      : 'This personal profile stays on this device.';
  String get eventLockedByOther => isRu
      ? 'Сейчас это событие правит другое устройство. Подождите или откройте просмотр.'
      : 'Another device is editing this event. Wait or view it read-only.';
  String get bookingMemberCreateHint => isRu
      ? 'На графике слоты записи. Нажмите слот или «Записаться», чтобы выбрать время.'
      : 'The schedule shows booking slots. Tap a slot or Book to pick a time.';
  String get bookAppointmentAction => isRu ? 'Записаться' : 'Book';
  String get bookingNoSessionsYet => isRu
      ? 'Владелец ещё не открыл запись. Когда появится график, слоты будут на календаре.'
      : 'The owner has not opened booking yet. Slots will appear on the calendar when they do.';
  String get pickBookingSession =>
      isRu ? 'Выберите запись' : 'Choose a booking';
  String get bookingSlotOnSchedule => isRu ? 'Слот записи' : 'Booking slot';
  String get renameProfile => isRu ? 'Переименовать' : 'Rename';
  String get deleteProfileTitle =>
      isRu ? 'Удалить профиль?' : 'Delete profile?';
  String deleteProfileMessage(String name) => isRu
      ? 'Профиль «$name» и все его события и бронирования будут удалены.'
      : 'Profile "$name" and all its events and bookings will be deleted.';
  String deleteSharedSpaceMessage(String name) => isRu
      ? 'Общий календарь «$name» удалится у всех участников. Ссылка перестанет работать.'
      : 'Shared calendar "$name" will be removed for every member. The invite link will stop working.';
  String leaveSharedSpaceMessage(String name) => isRu
      ? 'Вы выйдете из «$name». Календарь у остальных останется.'
      : 'You will leave "$name". Everyone else keeps the calendar.';
  String removeMemberMessage(String name) => isRu
      ? 'Убрать «$name» из этого календаря?'
      : 'Remove "$name" from this calendar?';
  String get removeMemberAction => isRu ? 'Убрать участника' : 'Remove member';
  String get memberRemoved => isRu ? 'Участник убран' : 'Member removed';
  String get cannotRemoveOwner =>
      isRu ? 'Владельца убрать нельзя.' : 'The owner cannot be removed.';
  String get delete => isRu ? 'Удалить' : 'Delete';
  String get linkCopied => isRu ? 'Ссылка скопирована' : 'Link copied';
  String linkCopiedWithUrl(String url) =>
      isRu ? 'Ссылка скопирована: $url' : 'Link copied: $url';
  String get scheduleDeleted =>
      isRu ? 'Расписание удалено' : 'Schedule deleted';
  String scheduleDeleteFailed(Object error) => isRu
      ? 'Не удалось удалить расписание: $error'
      : 'Failed to delete schedule: $error';
  String get deleteScheduleTitle =>
      isRu ? 'Удалить расписание?' : 'Delete schedule?';
  String deleteScheduleMessage(String title, String profileName) => isRu
      ? '«$title» будет удалено из профиля «$profileName».'
      : '"$title" will be removed from profile "$profileName".';
  String saveFailed(Object error) =>
      isRu ? 'Не удалось сохранить: $error' : 'Failed to save: $error';

  // ——— Профили ———
  String splitViewActive(String visibleLabel) => isRu
      ? 'Объединённый календарь: $visibleLabel'
      : 'Merged calendar: $visibleLabel';
  String get splitViewHint => isRu
      ? 'Включите несколько профилей, чтобы видеть их события вместе'
      : 'Enable multiple profiles to see their events together';
  String get inCalendar => isRu ? 'В календаре' : 'In calendar';
  String get primaryProfile =>
      isRu ? 'Основной (создание событий)' : 'Primary (creates events)';
  String get makePrimaryTooltip => isRu ? 'Сделать основным' : 'Set as primary';
  String get renameTooltip => isRu ? 'Переименовать' : 'Rename';
  String get deleteTooltip => isRu ? 'Удалить' : 'Delete';
  String themeTitle(String profileName) => isRu
      ? 'Тема основного профиля ($profileName)'
      : 'Primary profile theme ($profileName)';
  String get themeLight => isRu ? 'Светлая' : 'Light';
  String get themeDark => isRu ? 'Тёмная' : 'Dark';
  String get themeSystem => isRu ? 'Система' : 'System';
  String get themeMainProfileTitle =>
      isRu ? 'Тема основного профиля' : 'Main profile theme';
  String get themeAccentLabel => isRu ? 'Акцент' : 'Accent';
  String get themeAccentHint => isRu
      ? 'Цвет подсветки календаря: выбранный день, вкладки и статистика.'
      : 'Calendar highlight color: selected day, tabs, and stats.';
  String get themeAccentCustom => isRu ? 'Свой цвет' : 'Custom color';
  String get themeAccentSavePreset => isRu ? 'Сохранить пресет' : 'Save preset';
  String get themeAccentPresetSaved =>
      isRu ? 'Пресет акцента сохранён' : 'Accent preset saved';
  String get themeAccentDeletePreset =>
      isRu ? 'Удалить пресет' : 'Remove preset';

  // ——— Язык ———
  String get appName => 'Almanac';
  String get languageSection => isRu ? 'Язык' : 'Language';
  String get languageRu => 'Русский';
  String get languageEn => 'English';

  String monthYear(int month, int year) => '${monthName(month)} $year';

  /// Week title: month name in one month, compact numbers across months.
  /// Same month: `15-21 Июнь 2026`. Same year: `26.11-02.12.2026`.
  /// Cross-year: `26.12.2026-02.01.2027`.
  String weekRange(DateTime start, DateTime end) {
    if (start.month == end.month && start.year == end.year) {
      return '${start.day}-${end.day} ${monthName(start.month)} ${start.year}';
    }
    String two(int value) => value.toString().padLeft(2, '0');
    final startDay = two(start.day);
    final endDay = two(end.day);
    final startMonth = two(start.month);
    final endMonth = two(end.month);
    if (start.year == end.year) {
      return '$startDay.$startMonth-$endDay.$endMonth.${end.year}';
    }
    return '$startDay.$startMonth.${start.year}-$endDay.$endMonth.${end.year}';
  }

  @override
  String fullDate(DateTime date) =>
      '${monthName(date.month)} ${date.day}, ${date.year}';

  @override
  String agendaMonthYear(DateTime date) => isRu
      ? '${monthName(date.month)} ${date.year}'
      : '${monthName(date.month)} ${date.year}';

  @override
  String monthName(int month) {
    final names = isRu
        ? const [
            'Январь',
            'Февраль',
            'Март',
            'Апрель',
            'Май',
            'Июнь',
            'Июль',
            'Август',
            'Сентябрь',
            'Октябрь',
            'Ноябрь',
            'Декабрь',
          ]
        : const [
            'January',
            'February',
            'March',
            'April',
            'May',
            'June',
            'July',
            'August',
            'September',
            'October',
            'November',
            'December',
          ];
    return names[month - 1];
  }

  @override
  String shortWeekday(int weekday) {
    final names = isRu
        ? const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс']
        : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[weekday - DateTime.monday];
  }

  @override
  String weekday(int weekday) {
    final names = isRu
        ? const [
            'Понедельник',
            'Вторник',
            'Среда',
            'Четверг',
            'Пятница',
            'Суббота',
            'Воскресенье',
          ]
        : const [
            'Monday',
            'Tuesday',
            'Wednesday',
            'Thursday',
            'Friday',
            'Saturday',
            'Sunday',
          ];
    return names[weekday - DateTime.monday];
  }
}
