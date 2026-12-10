# Almanac — сводка проекта

Сводка составлена по коду репозитория (`pubspec.yaml`, `lib/`, платформенные каталоги, `firebase/`, `functions/`, `test/`, скрипты). Где вывод нельзя однозначно подтвердить исходниками, стоит пометка **[не подтверждено в коде]**.

Часть файлов в `docs/` и `TODO.md` описывает самохостинг на FastAPI и каталог `server/`. В текущем дереве каталога `server/` нет, пакета WebSocket в `pubspec.yaml` нет, HTTP-клиента к `/v1/...` в `lib/` нет. Рабочий облачный путь — **SpaceCloud** (Firebase / Firestore REST / память). Ниже зафиксировано состояние кода, а не старых документов.

## 1. Назначение и краткое резюме

**Almanac** (`pubspec.yaml`: `description: "A feature-first Flutter calendar app with local persistence."`, версия приложения `1.0.0+1`) — офлайн-календарь с несколькими изолированными профилями на устройстве.

Личные данные живут локально. Общие календари, запись на слоты и групповые планы идут через облако **SpaceCloud**: нативные SDK Firebase, тот же проект по REST (в том числе Windows) или in-memory заглушка, если конфига нет.

Пользователь работает с одного экрана календаря. Отдельных экранов логина, списка дел и настроек как маршрутов нет: настройки, входящие, создание и просмотр записи открываются панелями поверх календаря. Ориентация зафиксирована портретной (`lib/main.dart`, Android `screenOrientation`, iOS `UISupportedInterfaceOrientations`).

Профиль — рабочее пространство, не учётная запись устройства:

| Вид (`ProfileKind`) | Смысл в коде |
|---------------------|----------------|
| `personal` | Только это устройство. Облако не используется. |
| `collaborative` | Общий календарь: участники добавляют и правят события, если владелец не включил `membersViewOnly`. |
| `booking` | Владелец публикует слоты; участник записывается, календарь сам не правит. |

Роли: `owner` и `member`. Матрица прав — `ProfileAccess` в `lib/data/profiles/profile_kind.dart`.

## 2. Технологический стек

### Flutter и Dart

- Ограничение SDK: `environment.sdk: ^3.10.7` (`pubspec.yaml`).
- Канал и ревизия инструмента: Flutter **stable**, revision `3b62efc2a3da49882f43c372e0bc53daef7295a6` (`.metadata`).
- Человекочитаемая версия Flutter (например «3.xx.x») в репозитории не записана. **[не подтверждено в коде]**

Пакет не публикуется (`publish_to: none`).

### Стейт-менеджмент

**flutter_riverpod ^2.6.1.** Точка входа оборачивает приложение в `ProviderScope` и подменяет `localDataStoreProvider` уже открытым `LocalDataStore`.

Провайдеры лежат в `lib/state/`:

- `core_providers.dart` — конфиг, store, локаль;
- `profile_providers.dart` — активный профиль и видимые профили;
- `repository_providers.dart` — репозитории из store;
- `space_providers.dart` — `SpaceCloud`, локи, entitlement, заявки;
- `calendar_events_notifier.dart`, `calendar_navigation_notifier.dart`, `calendar_filter_providers.dart`, `calendar_toolbar_providers.dart`;
- `agenda_collapse_notifier.dart`, `pomodoro_session_notifier.dart`;
- `inbox_attention_providers.dart`, `session_pending_providers.dart`.

Отдельного DI-контейнера (`get_it`, `injectable`) нет. Зависимости — Riverpod-провайдеры и ручная передача в сервисы (`SpaceSyncService`, `CalendarEventService`, `EventLockService`).

### Навигация

**go_router ^17.3.0.** Роутер один (`appRouterProvider`) и не пересобирается вместе с `MaterialApp`. Почти весь UI — не маршруты, а листы и внутренние страницы хрома календаря (`_ChromePage` в `lib/calendar/calendar_screen.dart`).

Входящие ссылки слушает `DeepLinkListener` (`app_links`).

### Сеть и API

Рабочий удалённый API — интерфейс `SpaceCloud` (`lib/cloud/space_cloud.dart`). Реализация выбирается в `selectSpaceCloudTransport`:

1. `FirebaseSpaceCloud` — если поднялся native Firebase (`firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`, `firebase_messaging`);
2. `RestSpaceCloud` — Auth REST + Firestore REST через `package:http`, если есть `apiKey` и `projectId`, а native SDK нет (так устроен Windows: C++ Firestore в README `firebase/README.md` помечен как нелинкуемый);
3. `MemorySpaceCloud` — память store, тесты и запуск без конфига.

Google-вход: `google_sign_in` на мобильных; на десктопе — `google_desktop_sign_in` (loopback). Гость пространства входит анонимно (`signInSubscriber`).

Push: `firebase_messaging` + Cloud Functions (`functions/index.js`) шлют FCM при новом событии и новой заявке. Локальные напоминания — отдельно, без сети.

Подписка владельца: `in_app_purchase` (`PlayBillingEntitlement` / `EntitlementController`). Локальный Play-статус решает квоты в `lib/cloud/cloud_features.dart` (второе своё пространство, окно истории 12 месяцев вместо 2, фото, push, расширенный состав). Клиент пытается записать `ownerBilling/{uid}`, но правила Firestore эту запись запрещают. Ошибка записи не отменяет локальный статус и не блокирует `rosterOpen` на пространстве. Чтение того же флага из облака подписку не включает.

Лимит бесплатного состава — 3 участника, считая владельца (`freeSpaceMemberCap`). Его проверяет и клиент, и правила: гость увеличивает `invites/{code}.memberCount` на 1 в том же commit, что и создаёт свой member-документ. При `rosterOpen` потолок снимается.

Пакет `http` также используется отладочным `agentDebugLog` (POST на `127.0.0.1:7469`, только `kDebugMode`). Это не продуктовый API. Запросы Firestore REST идут через клиент с таймаутом 20 секунд.

Клиента к самописному REST `/v1/calendar/snapshot` и WebSocket-хаба в `lib/` нет. Поля `SERVER_URL` и `PlatformConfig.serverBaseUrl` в модели остались. Ссылка-приглашение кладёт `apiKey` и `projectId` только если они заданы на самом `SpaceInvite`; текущий конфиг проекта в ссылку сам не копируется.

### Локальное хранилище

- **sqlite3 ^3.3.3**, исходник подключается хуком из `third_party/sqlite3/sqlite3.c` (`hooks.user_defines` в `pubspec.yaml`).
- На VM/mobile файл `almanac.db` в каталоге документов приложения. Таблица одна: `persisted_snapshots (id, json, updated_at)` — целиком JSON-снимок, не нормализованная схема (`local_snapshot_store_io.dart`).
- На web тот же JSON в `localStorage` под ключом снимка (`local_snapshot_store_web.dart`).
- Поверх снимка — in-memory репозитории. Запись снимка идёт из `LocalDataStore` после изменений.
- Секреты Firebase-проекта, REST-токены и флаг Play-подписки — `flutter_secure_storage` (`firebase_project_store.dart`, `firebase_rest_gateway.dart`, `play_billing_entitlement.dart`).
- Вложения заметок — файлы через `attachment_storage` (`path_provider` на IO, отдельная web-реализация).
- `uuid` — идентификаторы.

### Кодогенерация

Нет `build_runner`, `freezed`, `json_serializable`, `riverpod_generator`, ARB/`gen-l10n`. Сериализация ручная (`toJson` / `fromJson`). Локализация — классы и `part`-файлы, не сгенерированные. `part` используется и у экрана календаря (`calendar_screen_actions.dart`, `calendar_active_view.dart`).

### Сторонние пакеты (из `pubspec.yaml`)

| Пакет | Зачем в коде |
|-------|----------------|
| `kalender` | Базовый тип `CalendarEvent`. Виджета `Kalender(` в `lib/` нет: сетки месяца/недели/года написаны своими виджетами. |
| `intl`, `timezone`, `flutter_localizations` | Даты и часовые пояса напоминаний. |
| `rrule` | Повторения RFC 5545. |
| `flutter_local_notifications`, `flutter_timezone` | Локальные напоминания. |
| `flutter_slidable` | Свайп строк списков. |
| `image_picker`, `file_picker`, `open_filex`, `share_plus` | Фото и файлы заметок, шаринг, открытие вложения. |
| `app_links` | Deep links. |
| `crypto` | Используется в облачных/подписных путях. Точный набор вызовов в этом файле не разбирался по каждому call site. |
| `web` | `localStorage` и web-специфичные IO. |
| `path` | Путь к `almanac.db`. |

Dev: `flutter_test`, `flutter_lints ^6.0.0`, `flutter_launcher_icons` (иконка из `assets/branding/app_icon.png`, adaptive foreground, фон `#FFFFFF`).

## 3. Архитектура и структура папок

Стиль — **feature-first**, без классических слоёв `domain/data/presentation` на каждую фичу. UI фичи часто вызывает репозиторий и облако напрямую. Общие куски вынесены в `core/`, `data/`, `state/`, `platform/`, `cloud/`.

```
almanac/
├── lib/
│   ├── main.dart                 # портрет, error guards, Firebase, store, напоминания
│   ├── app/app.dart              # MaterialApp.router, тема профиля, deep links, bootstrap
│   ├── core/                     # config, theme, ui-kit, l10n, router, io, network, error
│   ├── calendar/                 # экран, виды, формы, неделя, ICS, статистика месяца
│   ├── profiles/                 # профили, настройки, приглашения, облачная карточка
│   ├── booking/                  # офферы слотов и локальная запись (lock + persist)
│   ├── inbox/                    # входящие, без даты, заявки
│   ├── schedules/                # UI рабочих графиков
│   ├── finance/                  # накопления и расчёт оплаты смен
│   ├── pomodoro/                 # таймер, привязанный к событию
│   ├── notifications/            # локальные напоминания
│   ├── onboarding/               # слайды и coach поверх живого UI
│   ├── cloud/                    # SpaceCloud, Firebase, REST, квоты, синк, биллинг
│   ├── data/                     # репозитории, снимок, вложения, праздники, гости .ics
│   ├── platform/                 # bootstrap, push, виджет «Сегодня», высокая герцовка
│   └── state/                    # Riverpod
├── firebase/                     # rules, client.json.example
├── functions/                    # Cloud Functions (FCM)
├── android/ ios/ web/ windows/ linux/ macos/
├── test/                         # ~147 файлов *_test.dart
├── scripts/                      # release APK/AAB и web
├── tool/                         # иконка и sqlite amalgamation
├── third_party/sqlite3/
├── assets/branding/
└── docs/                         # база знаний; часть расходится с кодом (раздел 7)
```

Каталога `lib/sessions/` нет. Строки сессий остались в `lib/core/localization/strings_sessions.dart`. Тесты `test/sessions/` есть.

### Поток данных (как в коде)

```mermaid
flowchart TD
  UI[CalendarScreen и листы]
  RP[Riverpod notifiers и providers]
  MEM[In-memory репозитории]
  SNAP[(SQLite или localStorage: один JSON)]
  SYNC[SpaceSyncService]
  CLOUD[SpaceCloud: Firebase / REST / memory]

  UI --> RP
  RP --> MEM
  MEM --> SNAP
  UI --> SYNC
  SYNC --> CLOUD
  CLOUD -->|watchSpace / pull окна| SYNC
```

1. `main` открывает `LocalDataStore` (опционально с demo-событиями при `SEED_DEMO_DATA=true`, по умолчанию выключено).
2. UI меняет событие через `CalendarEventsNotifier` / `CalendarEventService` и профильные репозитории.
3. Store помечает снимок грязным и пишет JSON.
4. Для не-personal профиля `PlatformBootstrap` слушает `watchSpace`, тянет окно (`spaceSyncMonths`: 2 месяца без подписки, 12 с подпиской) и сбрасывает очередь `SpaceSyncPending` (`flushPending`).
5. Правка чужого события в общем пространстве берёт `eventLocks` через `EventLockService`.

Персональный профиль в облако не уходит (`SpaceSyncService.pullSpace` сразу выходит).

### Паттерны

- Репозитории в памяти + один персистентный снимок (`PersistedRepository` / codec версии `2`).
- Стратегия транспорта облака (`SpaceCloud` + `selectSpaceCloudTransport`).
- Условный импорт IO/web: снимок, файлы, картинки, открытие URL (`*_io.dart` / `*_web.dart`).
- Права — чистые функции и `ProfileAccess`, без отдельного policy-движка.
- Экран календаря — `part`-файлы действий и активного вида, чтобы не дробить State.

## 4. Функциональность

### Календарь

Режимы `CalendarMode`: **месяц, неделя, повестка (agenda), год**. У повестки есть режим доски (`agendaBoard`): канбан дня `todo` / `doing` / `done` (`EventBoardStatus`, `kanban_day_board.dart`).

Записи (`CalendarEntryKind`): событие со временем, заметка, чек-лист, цель накопления (проекция). Источники (`CalendarEntrySource`): личные, запись/слот/оффер, сгенерированная смена и override смены, проекция накопления, гостевой ICS. Часть источников только для отрисовки и в репозиторий событий не пишется.

Возможности, которые видны по типам и виджетам:

- создание и правка через диалоги (`create_event_dialog`, `edit_event_dialog`);
- несколько окон времени в один день (`extraIntervals`);
- повтор `RRULE` (ежедневно / еженедельно / ежемесячно / свой), дата окончания серии, исключения дат (`recurrence_exdate.dart`), правка одного вхождения или всей серии;
- напоминание «за N минут», дефолт в store — 15 минут (`defaultReminderMinutes`);
- цвет, фильтр по цветам, перенос на другую дату, дублирование, удаление;
- неделя: 3 или 7 дней, карусель колонок, перенос и ресайз, зум часа, отступы пустых часов, скрытие пустых часов;
- быстрые действия смены (пропуск, сверхурочные, неоплаченные минуты);
- чек-листы деревом;
- вложения заметок;
- Pomodoro на событии (работа/перерыв, по умолчанию 25/5);
- экспорт и импорт ICS (`ical_export.dart`, `ics_import.dart`);
- гостевые подписки на внешний `.ics` по URL (`GuestCalendarSubscription`, кэш событий в снимке);
- праздники РФ, фиксированные и переносы 2025–2026 (`russian_holidays.dart`);
- статистика месяца и расчёт оплаты смен (`month_statistics`, `work_pay_calculator.dart`: час / день / месяц, сверхурочные, бонус, НДС);
- быстрые шаблоны событий на профиль.

Одна кнопка создания открывает `CreateHubSheet`: событие, заметка, список, график, накопления и (у владельца облачного пространства) настройка записи. Пункт `collaborativeSession` в enum есть, в список действий `show()` он не добавляется.

### Профили

Создание, переключение, быстрое меню, менеджер профилей. У профиля свои имя, kind, роль, `ThemeMode`, seed и акцент. Можно смотреть несколько профилей сразу (`visibleProfileIds`). Настройки: уведомления, вид недели, локаль, акцент, гостевые календари (`settings_sheet.dart` и секции).

Облако владельца: карточка `owner_cloud_card.dart`, приглашение (`space_invite.dart`, `SharedPlaceGuide`), поля анкеты при входе, флаги `bookingOpen`, `rosterOpen`, `membersViewOnly`, удаление участника и пространства, удаление облачного аккаунта (локальные календари при этом остаются — комментарий в `SpaceCloud.deleteCloudAccount`).

### Запись и групповой план

- Услуги и рабочие окна пространства (`SpaceService`, `SpaceWorkWindow`), лист `space_booking_setup_sheet.dart`.
- Слоты проецируются на сетку (`space_slot_projection.dart`, `space_booking_slots.dart`).
- Заявка: создать, принять/отклонить, отменить, перенести (`SpaceCloud.bookSlot` / `decideRequest` / `cancelBooking` / `rescheduleBooking`).
- Входящие владельца показывают заявки (`inbox_booking_panel.dart`).
- Групповой план: слоты и голоса (`GroupPlan`, `group_plan_sheet.dart`, Firestore `plans` / `votes`, инвайт `planInvites`).
- `YdbOfferBookingService` — локальная запись в слот-событие с локом. Комментарий в файле: «Без сети». Имя YDB — наследие; сетевого клиента Yandex Database в `lib/` нет.

### Входящие

Три вкладки (`InboxSheetTab`): входящие события с автором, записи без даты, заявки на запись. Состав вкладок зависит от `ProfileAccess`. Непрочитанное и локальный «колокольчик» на запись хранятся в снимке (`inboxSeenEventIds`, `inboxLocalBellMinutes`).

### Графики

`CyclicWorkSchedule`: RRULE или сменный цикл N рабочих / M выходных. Пресеты `2/2`, `1/3`, `3/3`, `5/2`, `2/5`. Генератор раскладывает смены в события вида (`cyclic_schedule_generator.dart`). Оплата задаётся на графике (`PayRateMode` и ставки в `context_profile.dart` / `pay_types.dart`).

### Накопления

`SavingsGoal`: сумма, срок, уже отложено, обязательные траты, ритм (раз в месяц или аванс + зарплата), подушка 0/3/6 месяцев. Калькулятор и проекция платежей на календарь: `savings_calculator.dart`, `savings_goal_calendar_projection.dart`.

### Pomodoro

Полноэкранный лист `PomodoroTimerSheet`, состояние в `pomodoroSessionProvider`. Прогресс пишется в поля события (`EventPomodoroState`).

### Уведомления и виджет

- `EventReminderService` планирует ближайшие локальные уведомления по окнам времени события. Напоминания включаются попрофильно (`PlatformConfig.notificationsEnabled`).
- `PushNotificationService` регистрирует FCM-токен в SpaceCloud, если квота `usePush` это разрешает (`space_push_policy.dart`). Закрытое приложение получает push только если задеплоены Functions (так написано в `firebase/README.md`).
- Android home widget «Сегодня» (`TodayEventsWidget`, канал `com.discrutans.almanac/today_widget`) показывает до 5 событий текущего дня. На web вызов обрывается.

### Онбординг

Слайды с подсветкой живых контролов (`OnboardingSlide`: режимы, тело календаря, создание, входящие, фильтр, сворачивание, настройки). Флаг `onboardingSeen` в снимке.

### Высокая частота кадров

`HighRefreshRate` включает resampling жестов, увеличивает image cache и дергает MethodChannel `com.discrutans.almanac/high_refresh_rate`. На web нативный вызов пропускается.

## 5. Интерфейс и навигация

### Маршруты (`lib/core/router/app_router.dart`)

| Путь | Имя | Куда ведёт |
|------|-----|------------|
| `/` | `calendar` | `CalendarScreen` |
| `/join/:token` | `join` | redirect на `/` |
| `/book/:token` | `booking_public` | redirect на `/` |
| `/plan/:token` | `group_plan_public` | redirect на `/` |

Смысл ссылки обрабатывает не страница маршрута, а `DeepLinkListener`:

- приглашение в пространство (`parseSpaceInvite`, `parseBookSpaceInvite`) открывает `SharedPlaceGuide` с ролью join;
- токен группового плана открывает `GroupPlanVoteSheet`;
- прочие session-ссылки (`parseSessionDeepLink`) только делают `go('/')`.

Схемы, объявленные нативно:

- Android: `https://{host}/join|book|plan` (хост из `ALMANAC_DEEP_LINK_HOST`, по умолчанию `localhost`; autoVerify выключен для localhost), плюс `almanac://join`, `almanac://connect`, `almanac://space`;
- iOS: схема `almanac`, `FlutterDeepLinkingEnabled`. Associated Domains в `Info.plist` этим обзором по файлу не найдены. **[не подтверждено в коде]** для продакшен-universal links на iOS — смотреть entitlements отдельно, если они появятся в Xcode-проекте вне `Info.plist`.

### Хром календаря

Внутренние страницы `_ChromePage`: календарь, настройки, входящие, создание, события дня, просмотр события, планирование, настройка записи. Верхняя панель, тулбар режимов, полоса создания, фильтр цветов, лист дня, превью события, статистика месяца — `lib/calendar/widgets/chrome/`.

Неделя — отдельное семейство виджетов `lib/calendar/widgets/week/` (ось часов, карусель, хит-тест дропа, камера, pinch-zoom).

### Переиспользуемый UI

`lib/core/ui/`: кнопки, карточки, листы и диалоги, аватар, пустые состояния, колёса времени и длительности, сегменты, ссылки, скролл, тапы, панели форм. Токены: `AlmanacSpacing`, `AlmanacRadius`, `AlmanacSizes` (минимум 48 dp), `AlmanacBrand`, `AlmanacMotion` (`lib/core/theme/`).

Тема Material 3 собирается в `buildAlmanacTheme`. Светлая и тёмная завязаны на системную тему приложения, а поверх `MaterialApp` виджет `AlmanacProfileTheme` подменяет тему цветом активного профиля, не пересоздавая `MaterialApp`.

Палитра: акцент от `#9ECAFF` к `#CF2E64`, тёплый `#821C3F`, пресеты в настройках, пользовательские акценты пишутся в снимок.

### Локализация

Свои делегаты, без ARB. Языки: `ru` (fallback) и `en`. Строки разнесены по `strings_common.dart`, `strings_calendar.dart`, `strings_finance.dart`, `strings_sessions.dart`. Выбор языка хранится в снимке (`localeLanguageCode`). Плюс стандартные `GlobalMaterialLocalizations` / Widgets / Cupertino.

### Адаптивность

Брейкпоинты (`AlmanacBreakpoints`): телефон &lt; 600, планшет до 960, шире — desktop. Год: 2 / 3 / 4 колонки. `AlmanacAdaptiveContext` и `responsive_calendar_wrapper.dart` меняют отступы панелей и высоту тулбара. Отдельной desktop-раскладки с боковой навигацией в роутере нет: те же листы на ширине окна.

Ориентация приложения — только портрет, в том числе на iPad (`Info.plist`).

## 6. Модели данных и источники

### Локальный снимок (`LocalDataSnapshot`, `version: 2`)

Ключи JSON (`local_data_codec.dart`):

- профили и `activeProfileId`, `visibleProfileIds`;
- `eventsByProfile`, `schedulesByProfile`;
- `templatesByProfile`, `requestsByProfile` (локальные шаблоны и заявки записи);
- `groupPlansByProfile`, `savingsGoalsByProfile`;
- `platformConfigsByProfile` (URL, api key, device id, push token, auto push/pull, уведомления, роль);
- настройки UI: локаль, онбординг, неделя (дни, пустые часы, паддинг, зум), режим календаря, доска повестки, дефолты напоминания и Pomodoro, свои акценты;
- быстрые шаблоны и гостевые ICS по профилю;
- `spaceCloud` (память `MemorySpaceCloud`, если транспорт — memory);
- входящие: увиденные id и локальные колокольчики;
- очередь синка: `spaceDirtyEvents`, `spaceDeletedEvents`.

Репозитории store: профили, события, графики, booking, group plan, цели, platform config.

`AppEvent` расширяет `CalendarEvent` из `kalender`: заголовок, окна времени, цвет, чек-лист, RRULE, автор, канбан, финансы, смена, Pomodoro, вложения, напоминание, признак «без даты».

### Firestore (правила `firebase/firestore.rules`)

| Путь | Назначение |
|------|------------|
| `invites/{code}` | Карточка пространства для гостя: имя, вид, `memberCount`, флаги. Список запрещён |
| `planInvites/{token}` | Инвайт группового плана. Голоса гостя — `planInvites/{token}/votes` |
| `ownerBilling/{uid}` | Флаг подписки. Читает только этот uid, запись клиента запрещена |
| `spaces/{spaceId}` | Пространство. Читают только участники |
| `spaces/{id}/members` | Участники и `fcmToken`. Список — только для участников |
| `spaces/{id}/events` | События |
| `spaces/{id}/services`, `windows` | Услуги и окна записи |
| `spaces/{id}/requests` | Заявки |
| `spaces/{id}/plans` и `votes` | План и голоса участников пространства |
| `spaces/{id}/slotLocks`, `eventLocks` | Локи слота и события |

Правила требуют вход (`request.auth`). Пространство и его состав гость до входа не читает: он видит карточку на `invites/{code}`. Вход — один commit: `memberCount` на приглашении становится на 1 больше, и появляется свой member с этим кодом. Пока `rosterOpen` выключен, счётчик должен быть меньше 3. Второе приглашение для уже существующего пространства создать нельзя. Писать события может владелец или участник collaborative без `membersViewOnly`. Создание booking-события участником завязано на свою заявку. Список инвайтов запрещён (`allow list: if false`), чтение по id — да.

Storage rules: `firebase/storage.rules` (загрузка фото; в клиенте фича `CloudFeature.uploadPhoto` только при подписке).

### Переменные окружения (`AppConfig.fromEnvironment`)

| dart-define | По умолчанию | Что делает код |
|-------------|--------------|----------------|
| `SERVER_URL` | пусто | Поле конфига. Вызовов, которые ходят на этот URL как на API, в `lib/` не найдено. |
| `ENABLE_REMOTE_SYNC` | `false` | Поле конфига. Провайдеры `isRemoteSyncConfiguredProvider` и `hasWorkspaceBackendProvider` удалены. |
| `PUSH_DEVICE_TOKEN` | пусто | Запасной FCM-токен для `PushNotificationService`, если системный токен недоступен. |
| `SEED_DEMO_DATA` | `false` | Demo-события при пустой базе. Скрипты релиза передают `false`. |
| `GOOGLE_SERVER_CLIENT_ID` | пусто | Web OAuth client id для native Google Sign-In, если его нет в конфиге проекта. |

Дополнительно Gradle: свойство `ALMANAC_DEEP_LINK_HOST` (плейсхолдер манифеста).

Секреты клиента в git не кладутся: `google-services.json`, `GoogleService-Info.plist`, `lib/firebase_options.dart`, `firebase/client.json` описаны в `firebase/README.md` как локальные копии. В репозитории есть `firebase/client.json.example` и `firebase/firebase_options.example.dart`.

Подпись Android release: `android/key.properties` + keystore. Если файла нет, release-сборка ключ debug не подставляет (`android/app/build.gradle.kts`).

## 7. Конфигурация, сборки, тесты и остальное

### Платформы

Каталоги есть у **Android, iOS, Web, Windows, Linux, macOS**.

| Платформа | Идентификатор | Заметки из конфигов |
|-----------|---------------|---------------------|
| Android | `com.discrutans.almanac` | `minSdk` / `targetSdk` / `compileSdk` берутся из Flutter Gradle plugin, числа в `build.gradle.kts` не зашиты. Java/Kotlin 17. Impeller включён (`EnableImpeller=true`). Core library desugaring включён. |
| iOS | `com.discrutans.almanac` | Портрет, фон: `remote-notification`, `fetch`. Камера и фото — для вложений заметок. ATS разрешает локальную сеть. Bonjour `_http._tcp`. |
| macOS | `com.discrutans.almanac` (`macos/Runner/Configs/AppInfo.xcconfig`) | Тот же идентификатор, что у Android. Окно 960×640…1280×800. |
| Linux | `com.discrutans.almanac`, бинарь `almanac` | GTK runner. Окно 960×640…1280×800. |
| Windows | бинарь `almanac` | Окно альбомное, от 960×640 до 1280×800. Native Firestore не линкуется; облако идёт через REST, если есть `firebase/client.json`. |
| Web | base href при Pages: `/almanac/` | Снимок в `localStorage`. Портрет, как у APK. Сборка `scripts/build_web_github.ps1` подставляет `firebase/client.json` того же проекта, что и Android. В браузере облако идёт через REST: веб-SDK не принимает Android `appId`. |

Разрешения Android: `INTERNET`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `CAMERA`, `READ_EXTERNAL_STORAGE` (maxSdk 32), `SCHEDULE_EXACT_ALARM`. Виджет `TodayEventsWidget`. Ресиверы `flutter_local_notifications`.

Cleartext HTTP: в `main` запрещён; в `debug` и `profile` разрешён. Комментарий debug-конфига всё ещё говорит «HTTP к FastAPI в LAN».

### Сборки и скрипты

- `scripts/build_release_empty.ps1` — APK и AAB без demo-данных, `--obfuscate --split-debug-info=build/debug-info`. Флаги `-SkipTests`, `-RequireCloud`. Предупреждение в скрипте: не передавать `ALMANAC_FAKE_OWNER_SUB`.
- `scripts/build_web_github.ps1` и workflow `.github/workflows/github-pages.yml`: `flutter build web --release --base-href /almanac/ --dart-define=SEED_DEMO_DATA=false`. Локальный скрипт добавляет `--dart-define-from-file` из `firebase/client.json`. Workflow берёт те же поля из секретов Actions, если они заданы. Публикация `build/web` на GitHub Pages. Триггер: push в `main`, `master`, `cursor/agenda-board-week-polish` и ручной запуск.
- `tool/setup_sqlite_amalgamation.ps1` — подготовка `third_party/sqlite3`.
- `tool/generate_app_icon.py`, `generate_app_icon_from_svg.mjs`, `prepare_uploaded_app_icon.py`, `install_app_icons.py` — иконка.

Флейворов (`productFlavors`) в Gradle нет. Окружения — dart-define и наличие Firebase-конфигов, не flavor.

### Firebase Functions

`functions/` — Node 20, `firebase-admin` и `firebase-functions`. Два триггера:

- `onSpaceEventWrite` — FCM участникам при создании события (без даты пропускается; booking-событие не шлётся владельцу, его закрывает заявка);
- `onSpaceRequestCreate` — уведомление владельцу о заявке.

Деплой functions требует Blaze (`firebase/README.md`). Правила Firestore/Storage можно выкатить и на Spark.

### Тесты

`flutter test`. Около **147** файлов `test/**/*_test.dart`: календарь и неделя, облако и правила, профили, финансы, графики, входящие, онбординг, layout на ширине 360, виджеты, доменные репозитории. `analysis_options.yaml`: `flutter_lints`, `strict-casts`, `strict-raw-types`, предупреждения на мёртвый код и неиспользованные импорты, `prefer_const_*`, `unawaited_futures`, `prefer_single_quotes`.

В `docs/architecture.md` есть ограничение: `ErrorWidget.builder` нельзя менять из `AlmanacApp.build`, иначе ломаются widget-тесты; гарды ставятся только в `main()` (`installAlmanacErrorGuards`). Это согласуется с тем, что `AlmanacApp` гарды не ставит.

### Расхождения и незакрытые места

Явных `TODO` / `FIXME` в `lib/**/*.dart` нет (поиск по этим маркерам пустой, кроме слова «незавершённый» в комментарии про скролл повестки).

Что видно как наследие или долг:

1. **Документы против кода.** `docs/architecture.md`, `docs/platform-api.md`, `docs/self-hosted.md`, `TODO.md` описывают FastAPI, SQLite/YDB на сервере, WebSocket `/v1/ws/sessions` и каталог `server/`. Этого дерева и клиента в репозитории нет. `README.md` корня уже говорит, что отдельного FastAPI/YDB-сервера нет и облако — Firebase. Оглавление `docs/README.md` со старыми страницами при этом остаётся.
2. **Поля самохостинга.** `PlatformConfig.serverBaseUrl`, `apiKey`, `publicOrigin`, `autoPush` / `autoPull` и dart-define `SERVER_URL`, `ENABLE_REMOTE_SYNC` в модели остаются. `remoteSyncEnabled`, `ENABLE_AUTO_REMOTE_SYNC` и провайдеры `remote_config_providers.dart` из кода убраны. Пустая кнопка повестки, которая смотрела на Server URL, тоже убрана. Строки сервера и YDB в `strings_sessions.dart`, на которые не ссылался UI, удалены.
3. **Имя YDB.** `YdbOfferBookingService` остаётся локальной записью. Сервис сам пишет «Без сети». UI настроек YDB в `lib/profiles/` не найден.
4. **Отладочный ingest.** `agentDebugLog` шлёт POST на localhost только в debug (`main.dart`, открытие снимка). В release вызов ничего не отправляет.
5. **Идентификатор приложения.** Android, iOS, macOS и Linux используют `com.discrutans.almanac`. Для Firebase iOS в `firebase/README.md` приложение заводится отдельно; `GoogleService-Info.plist` в дереве нет.
6. **Квоты.** Бесплатный состав (3, считая владельца) проверяют клиент и правила входа по приглашению. Одно бесплатное своё пространство и окно истории по-прежнему считаются на клиенте.
7. **Пункт хаба `collaborativeSession`** в enum и в иконках есть, в список `CreateHubSheet.show` не попадает.
8. **Маршруты `/join`, `/book`, `/plan`** сразу редиректят на `/`. Поведение ссылки целиком в `DeepLinkListener`; если слушатель не успеет или URI не распарсится, пользователь остаётся на пустом календаре без отдельной страницы ошибки. Отдельного экрана ошибки ссылки в роутере нет.
9. **Праздники.** Переносы зашиты для 2025 и 2026 (`russian_holidays.dart`). Годы дальше этого диапазона в обзоре файла не проверялись построчно; фиксированные даты месяца/дня есть.
10. **Комментарии «Проверено 2026-11-03 / 2026-11-04»** помечают принятый UX (неделя, входящие, кнопка создания, напоминания). Это договорённость в коде, не тест.

Интеграции, которые в коде есть и работают как продуктовый контур: Firebase Auth (Google и анонимный), Firestore, Storage, FCM, Cloud Functions, Google Play Billing, локальные уведомления, Android app widget, deep links `app_links`, ICS, галерея/камера. Интеграции, которые документы обещают, а клиент не вызывает: собственный FastAPI, YDB, WebSocket-хаб сессий.
