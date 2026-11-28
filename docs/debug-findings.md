# Журнал дебага Almanac

Кампания: 2026-11-05. План: `комплексный_дебаг`.

## Итог

| Волна | Результат |
|-------|-----------|
| Проход 0 baseline | analyzer 145 info/warning; server pytest 19 ok; Flutter было **+636 −18** |
| P1-01 / P1-02 | overflow недели и stats 1.6 исправлены |
| Проход 1а | удалены тесты `@Deprecated` week UI; CreateHub вложен в layout-тесты |
| Проход 11 docs | `TODO.md` poll/auto-sync; путь `qa-checklist.md` |
| Suite после волн | **+645** (`scripts/build_release_empty.ps1`) |
| APK | `build/app/outputs/flutter-apk/almanac-release-empty.apk` (67.1MB) |
| Web / GitHub Pages | `flutter build web` ок; ветка `gh-pages` запушена. Pages API 422: репозиторий private, бесплатный план не даёт github.io |
| Заблокировано | живой FastAPI/WS e2e (`SessionPage`), FCM, tap по системному уведомлению |

Verified UX (`Проверено 2026-11-03/04`) не рефакторился. Правки — overflow и тесты/docs.

---

## Проход 0 — Baseline

- `flutter analyze`: 145 issues, без error
- `python -m pytest tests/ -q` в `server/`: 19 passed
- Полный `flutter test` до фиксов: +636 −18, почти все — overflow недели при переключении на «Неделя»

Docs-drift (закрыт в проходе 11):

- `TODO.md` debounce / poll 45 с → код delay 0 / poll 10 с
- `qa-checklist.md` `test/server_url_test.dart` → `test/platform/server_url_test.dart`
- `CalendarFlowController` в `lib/` нет: это имя из docs для `calendar_screen_actions.dart`, класс не вводим (verified UX)

---

## Проход 1 — Статика

| Тема | Факт |
|------|------|
| Dual week DnD | Live: `week_carousel_unified` **и** `WeekEventsDropGrid` в `week_events_panel.dart` |
| Создание | `+` → `CreateHubSheet` («Что создать?»), не сразу форма |
| Inbox | REST + `legacy_local_pending_panel` |
| Права | `ProfileAccess` в `profile_kind.dart` согласован с CreateHub (`canCreateEvents` / schedules / booking) |
| Мёртвый UI | `WeekEventTile`, `WeekTimelineBlueprint` — `@Deprecated`, не на экране |

---

## Проход 1а — Тесты

**Удалены**

- `test/calendar/week_event_tile_test.dart`
- `test/calendar/week_day_timeline_test.dart`
- кейсы только на `weekSquareHourHeight` / `weekAllDayBandHeightForCounts`

**Обновлены (сценарий жив, вход через хаб)**

- `test/layout/create_event_workspace_test.dart`
- `test/layout/happy_path_stability_test.dart`

**Оставлены:** миграции snapshot, `InMemoryBookingRepository`, `WeekEventsDropGrid` (ещё в live week).

---

## Проходы 2–10 — модули (автотесты)

| Проход | Покрытие suite | Статус |
|--------|----------------|--------|
| 2 данные | `test/data/*`, reminders unit | ok |
| 3 chrome | create workspace, settings sheet, toolbar | ok после CreateHub |
| 4 виды | week_*, agenda, kanban, year, month_date_select | ok; overflow P1-01 |
| 5 CRUD | happy path, overlap, preview, recurrence | ok |
| 6 планирование | schedules, pay, savings, pomodoro | ok |
| 7 inbox | pending booking unit; **ручные нотификации — blocked** | ok / blocked |
| 8 профили | create_profile, onboarding | ok |
| 9 платформа | `test/platform/*`, `deep_link`, server pytest; **живой WS/SessionPage — blocked** | ok / blocked |
| 10 вёрстка | responsive 320–1280, 360 smoke, textScale 1.6 | ok после P1-02 |

---

## Находки и фиксы

| ID | Суть | Решение |
|----|------|---------|
| **P1-01** | `_TileBody` 53.8px в ячейке 30.3px (`Ежедневный стендап`) | title/time по `maxHeight` в `week_hour_event_tile.dart` |
| **P1-02** | Row статистики +125px при textScale 1.6 | `Flexible` + ellipsis в `month_statistics_content.dart` |
| **P2-01** | тесты минуют CreateHub | обновлены create/happy-path |
| **P2-02** | тесты `@Deprecated` week | удалены файлы |
| **P3-01** | TODO/qa paths | поправлены |
| **P3-02** | `CalendarFlowController` в docs | уточнено: это `calendar_screen_actions.dart`, класс не добавляем |
| **P4-01** | web `dart:ffi` / sqlite3 | snapshot → localStorage; dart:io за условными export |
| **blocked** | SessionPage / живой WS, FCM, tap по уведомлению | нет стенда и устройства; на web reminders no-op (`kIsWeb`) |

Анализатор: unused imports в тестах, discarded_futures — не P0.

---

## Firebase three modes — ворота

Кампания: 2026-11-17. План: `firebase_three_modes`. Verified UX недели/барабанов/входящих не трогали. CreateHub: `collaborativeSession` скрыт (явный запрос плана).

### 1. Firebase Spark bootstrap

**Пул:** `.gitignore` (`google-services.json`, `GoogleService-Info.plist`, `lib/firebase_options.dart`); `firebase/firestore.rules`, `firebase/storage.rules`, `firebase.json`, `*.example`; `lib/cloud/*` (окно ±2 месяца, фото только по запросу, MemorySpaceCloud для CI).

**Не трогали:** неделя, барабаны, CreateHub chrome кроме скрытия сессии, входящие.

**Код:** секреты не в исходниках; `ProfileKind.personal` не синкается.

**Логика:** `test/cloud/space_sync_window_test.dart`, фото/квота в `space_cloud_logic_test.dart`.

**Сценарий:** создать пространство → события в окне месяца ±2; старше остаются локально; фото не уезжает без согласия.

### 2. Identity + invite

**Пул:** `create_space_sheet`, `join_space_sheet`, `space_invite`, `workspace_catalog` (имя из полей), `app_router` (`almanac://space?code=`).

**Логика:** invite без api key; `memberDisplayName` не «Гость»; join без обязательного поля падает.

**Сценарий:** создатель `signInOwner`; подписчик по ссылке заполняет поля создателя; в списке членов — имя.

### 3. Личные напоминания

**Пул:** `event_lookup.dart`, `_openEventById` по всем профилям, `EventReminderService.pendingEventId`.

**Логика:** `test/calendar/event_lookup_test.dart`.

**Сценарий:** тап по напоминанию → открывается событие, не только активный профиль.

### 4. Общая сетка + push

**Пул:** `SpaceSyncService` push/pull, `CreateHubAction.collaborativeSession` не в списке, конфликт через `event_overlap`.

**Логика:** titled event + push log после pull второго пользователя; overlap не затирает название.

**Сценарий:** А ставит «школа 18:00» → у Б то же название и запись в push log.

### 5. Запись на слот

**Пул:** `space_booking_setup_sheet`, `SpaceSlotProjection`, tap слота `_bookSpaceGridSlot`, транзакция `bookSlot` (отклоняет пересечение).

**Логика:** free slots skip occupied; повторный bookSlot → `StateError`.

**Сценарий:** клиент тапает свободный слот на неделе → заявка; SessionPage не открывается (`/session` → `/`).

### 6. Legacy + квота

**Пул:** скрыты Server URL / PlatformLinks / FastAPI sync UI; CreateHub booking → услуга/окна; SessionPage с продукта снят redirect'ом; `spaceCloudFull` хозяину.

**Логика:** `MemorySpaceCloud(maxWrites: 1)` кидает `SpaceQuotaExceeded`, прошлые данные живы.

**Сценарий:** квота → сообщение «облако заполнено», локальный календарь цел.

**Блокеры:** живой Firebase/FCM на устройстве без `google-services.json` (gitignore). Контракт закрыт MemorySpaceCloud.

---

## Live Firebase + FCM — ворота

Кампания: 2026-11-17. План: `live_firebase_fcm`. Verified UX не трогали.

### 1. SDK + bootstrap

**Пул:** `pubspec` firebase_*; gradle google-services только если есть json; `initializeFirebaseIfAvailable` в `main.dart`; без конфига — MemorySpaceCloud.

**Код:** секреты gitignored; тесты не требуют Firebase.

### 2. FirebaseSpaceCloud

**Пул:** `lib/cloud/firebase_space_cloud.dart`, `invites/{code}`, транзакция `slotLocks`, правила без list всех spaces.

**Логика:** CI — MemorySpaceCloud (invite, имя, слот, квота). Live — Google / anonymous.

### 3. Синк ±2 месяца

**Пул:** `watchSpace` snapshots; `PlatformBootstrap` pull + listeners.

### 4. FCM

**Пул:** `PushNotificationService` на firebase_messaging; `functions/index.js` onWrite events / onCreate requests; тап → `pendingEventId`.

**Ручной QA (два телефона, приложение закрыто):**
- А ставит «школа 18:00» в общем календаре → у Б пуш и событие на сетке.
- Клиент занимает слот → у мастера пуш и событие с именем клиента; локальное напоминание за 15 мин.
- Тап по пушу открывает событие (`pendingEventId`).
- Без `google-services.json` / не задеплоенных Functions — blocked на стенде; CI остаётся на MemorySpaceCloud.

### 5. Запись в SQLite

**Пул:** `SpaceSyncService.persistBooking` + event из `bookSlot`; напоминание 15 мин.

**Логика:** тест titled master event.

### 6. Квота

Как раньше: `SpaceQuotaExceeded` → «облако заполнено».

**Ворота 2026-11-17:** `flutter analyze` на cloud/bootstrap/push — без error. `flutter test test/cloud test/calendar` — 388 passed. Живой FCM на двух телефонах требует конфиги + Blaze Functions; без них приложение остаётся на MemorySpaceCloud.

---

## Лёгкий старт без Firebase-проекта

Кампания: 2026-11-18. Firebase-проекта нет — штатный режим на одном телефоне не должен ждать консоль.

**Пул:** `MemorySpaceCloud` в SQLite-снимке (`spaceCloud`); `LocalDataStore.localSpaceCloud`; `spaceCloudProvider` берёт его, если Firebase не готов. Профили семьи/записи после перезапуска поднимаются через `adoptProfile`. Онбординг: слайд «Три календаря». Тексты старта без требования Google.

**Логика:** json round-trip пространства; стабильный invite у adopted профиля.

**Сценарий:** создать семью/запись → закрыть приложение → слоты, члены и ссылка на месте. Второй телефон без облака по-прежнему не получит пуш.

---

## Invite paste UX

Кампания: 2026-11-19.

**Пул:** `parseSpaceInviteText` (пробелы/кириллица в name, только code); `spaceInviteNotFound` отдельно от «не Almanac»; после создания листается ссылка и куда вставлять (профили → подключиться).

**Логика:** тест broken name + bare code.

**Сценарий:** вставка `almanac://space?code=…&name=Общий календарь` больше не «не Almanac»; чужой телефон без облака видит «календарь не найден».

---

## Один Профиль в настройках

Кампания: 2026-11-19. План: `unify_profile_create`.

**Пул:** вкладки Профиль | Календарь | Оформление | Данные; Сервер и `WorkspaceSegmentBar` скрыты. `ProfileManagerSheet`: список → модерация выбранного → Создать. `CreateProfileSheet`: личный / общий / запись / по ссылке, без YDB.

**Логика:** `test/profiles/create_profile_sheet_test.dart`, `test/profiles/profile_manager_sheet_test.dart`, `test/layout/settings_sheet_scroll_test.dart`.

**Сценарий:** настройки открываются на Профиле; у личного — «только на этом телефоне»; у общего — ссылка и поле анкеты; у записи — плюс услуга/окна; Создать не предлагает облако/YDB.

---

## Одинаково на телефоне и Windows

Кампания: 2026-11-19. План: `unify_all_devices`.

**Пул:** `RestSpaceCloud` (Auth REST + Firestore REST, те же `spaces` / `invites` / `slotLocks`); `spaceCloudProvider`: native → REST → Memory. Windows CMake-stubs без C++ Firestore. Google на ПК — loopback OAuth. `firebase/client.json` gitignored.

**Не трогали:** неделю, барабаны, CreateHub, входящие (`Проверено 2026-11-03/04`). FCM закрытого приложения — только телефон.

**Логика:** `test/cloud/rest_space_cloud_test.dart` — invite, окно событий, overlap `slotLocks`, квота.

**Сценарий:** ПК создаёт общий → ссылка → телефон видит события; запись с телефона видна на ПК. Без `client.json` / `firebase_options` Windows остаётся на Memory.

