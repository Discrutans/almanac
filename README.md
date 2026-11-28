# Almanac

Flutter-календарь: локальный SQLite и облако SpaceCloud (Firebase).

**Без логина и регистрации на своём сервере.** Личные данные живут в профилях на устройстве. Общие календари — через SpaceCloud.

## Системные требования

| Компонент | Требование |
|-----------|------------|
| Клиент | [Flutter](https://docs.flutter.dev/get-started/install) с Dart SDK **^3.10.7** |
| ОС разработки | Windows, macOS или Linux; Android/iOS SDK для мобильной сборки |

## Локальный запуск клиента

```bash
flutter pub get
flutter run
```

Горячая перезагрузка UI на Windows: клавиша **`r`** в терминале `flutter run`. Если не подхватились новые типы/поля — **`R`**. На телефоне нужен новый APK.

Release APK подписывается ключом из `android/key.properties` + `android/keystore/almanac-upload.jks` (оба в `.gitignore`). Шаблон: `android/key.properties.example`. Без этих файлов Gradle возьмёт debug-ключ.

Пустой релиз (без demo-данных, с обфускацией): APK для установки с компьютера и AAB для Play (`almanac-release-empty.aab`).

```powershell
.\scripts\build_release_empty.ps1
```

Флаги: `--obfuscate --split-debug-info=build/debug-info`. Каталог символов нужен, чтобы расшифровать stack traces. HTTP cleartext разрешён только в debug/profile (LAN/home-lab); release требует HTTPS.

Тесты:

```bash
flutter test
```

На Windows, если `flutter test` ругается на `PROGRAMFILES(X86)`:

```bat
cmd.exe /c "set \"PROGRAMFILES(X86)=C:\Program Files (x86)\" && flutter test"
```

## Переменные окружения (dart-define)

Передаются в `flutter run` / `flutter build`:

```bash
flutter run --dart-define=SERVER_URL=http://192.168.10.100:8080
```

| Имя | По умолчанию | Назначение |
|-----|--------------|------------|
| `SERVER_URL` | пусто | запасной адрес API |
| `ENABLE_REMOTE_SYNC` | `false` | snapshot-sync с сервером |
| `ENABLE_AUTO_REMOTE_SYNC` | `true` | фоновый push после локальных правок |
| `PUSH_DEVICE_TOKEN` | пусто | FCM token устройства |
| `SEED_DEMO_DATA` | `false` | demo-события при пустой БД |

Код: `lib/core/config/app_config.dart`.

Облако: Firebase / SpaceCloud (`lib/cloud/`). Отдельного FastAPI/YDB-сервера в репозитории нет.

Маршруты клиента: `/` календарь; `/join`, `/book`, `/plan` — deep link на календарь / SpaceCloud.

## Документация

- **[docs/README.md](docs/README.md)** — **оглавление** всей базы знаний (с чего начать)
- **[docs/project-guide.md](docs/project-guide.md)** — обзор приложения (экраны, UI, функции; сверено с кодом)
- [docs/audit-report.md](docs/audit-report.md) — audit doc↔code, UI surfaces, UX debt
- [docs/architecture.md](docs/architecture.md) — стек, папки, поток данных
- [docs/features.md](docs/features.md) — детальный **реестр функций** (модули; см. project-guide §11)
- [docs/week-ui.md](docs/week-ui.md) — spec недельного вида для разработчиков
- [docs/perf-scroll.md](docs/perf-scroll.md) — скролл и UI под 90/120/144 Гц
- [docs/infoDB.md](docs/infoDB.md) — данные и API (кратко)
- [docs/app-links.md](docs/app-links.md) — Android / iOS deep links
- [docs/qa-checklist.md](docs/qa-checklist.md) — ручной QA
- [TODO.md](TODO.md) — статус платформенного чеклиста

## Структура (кратко)

| Путь | Назначение |
|------|------------|
| `lib/main.dart` | Точка входа |
| `lib/app/` | `AlmanacApp` |
| `lib/core/` | theme, ui, localization, config, router |
| `lib/calendar/`, `finance/`, `schedules/`, `profiles/` | UI и домены |
| `lib/cloud/` | SpaceCloud (Firebase) |
| `lib/data/`, `lib/platform/`, `lib/state/` | persistence, Riverpod |
| `docs/` | архитектура, реестр функций, API, QA |
