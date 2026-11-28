import 'package:almanac/app/app.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/ui/almanac_scroll.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/profiles/settings_sheet.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('settings sheet scrolls on a phone without overflow', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    const viewport = Size(390, 844);
    tester.view.physicalSize = Size(
      viewport.width * tester.view.devicePixelRatio,
      viewport.height * tester.view.devicePixelRatio,
    );
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          locale: const Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          scrollBehavior: const AlmanacScrollBehavior(),
          theme: buildAlmanacTheme(
            seedColor: Colors.blue,
            brightness: Brightness.light,
          ),
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => SettingsSheet.show(context),
                    child: const Text('open'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Настройки'), findsOneWidget);
    expect(find.text('Профиль'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Время'));
    await tester.pumpAndSettle();
    expect(find.text('Уведомления'), findsOneWidget);
    expect(find.text('Напоминания о событиях'), findsOneWidget);
    expect(find.text('Проверить уведомление'), findsOneWidget);
    expect(find.text('Таймер концентрации'), findsOneWidget);
    expect(find.text('7 дней'), findsNothing);

    await tester.tap(find.text('Календарь'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Вид'), findsOneWidget);
    expect(find.text('Уведомления'), findsNothing);
    expect(find.text('Таймер концентрации'), findsNothing);
    expect(find.text('Планирование'), findsNothing);
    expect(find.text('7 дней'), findsOneWidget);
    expect(find.text('3 дня'), findsOneWidget);
    expect(find.text('Рабочее расписание'), findsNothing);
    expect(find.text('Цели накопления'), findsNothing);
    expect(find.text('Подсказки'), findsNothing);
    expect(find.text('Экспорт .ics'), findsNothing);
    expect(find.text('Скрыть пустые часы'), findsNothing);

    await tester.tap(find.text('Данные'));
    await tester.pumpAndSettle();
    expect(find.text('Язык'), findsOneWidget);
    expect(find.text('Подсказки'), findsOneWidget);
    expect(find.text('Обмен'), findsOneWidget);
    expect(find.text('Экспорт .ics'), findsOneWidget);
    expect(find.text('Подписка на календарь'), findsWidgets);
    expect(find.text('Discrutans'), findsOneWidget);
    expect(find.text('Профиль на GitHub'), findsOneWidget);
    expect(find.text('Готово'), findsOneWidget);
  });

  testWidgets('settings Done is on the first frame', (tester) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    const viewport = Size(390, 844);
    tester.view.physicalSize = Size(
      viewport.width * tester.view.devicePixelRatio,
      viewport.height * tester.view.devicePixelRatio,
    );
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          locale: const Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          scrollBehavior: const AlmanacScrollBehavior(),
          theme: buildAlmanacTheme(
            seedColor: Colors.blue,
            brightness: Brightness.light,
          ),
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => SettingsSheet.show(context),
                    child: const Text('open'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pump();

    expect(find.text('Готово'), findsOneWidget);
    expect(find.byType(CustomScrollView), findsWidgets);
  });

  testWidgets('appearance presets update without opening the full picker', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    const viewport = Size(390, 844);
    tester.view.physicalSize = Size(
      viewport.width * tester.view.devicePixelRatio,
      viewport.height * tester.view.devicePixelRatio,
    );
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          locale: const Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          scrollBehavior: const AlmanacScrollBehavior(),
          theme: buildAlmanacTheme(
            seedColor: Colors.blue,
            brightness: Brightness.light,
          ),
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => SettingsSheet.show(context),
                    child: const Text('open'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Данные'));
    await tester.pumpAndSettle();

    expect(find.text('Ещё параметры'), findsOneWidget);
    expect(find.text('Свой цвет'), findsNothing);

    await tester.tap(find.byIcon(Icons.check_rounded).first);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings profile pane fits a phone chrome', (tester) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    store.markOnboardingSeen();
    const viewport = Size(390, 844);
    tester.view.physicalSize = Size(
      viewport.width * tester.view.devicePixelRatio,
      viewport.height * tester.view.devicePixelRatio,
    );
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: const AlmanacApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('settings-workspace')), findsOneWidget);
    expect(find.text('Профиль'), findsWidgets);
    expect(
      find.text('Включите несколько профилей, чтобы видеть их события вместе'),
      findsOneWidget,
    );
    expect(find.text('Создать профиль'), findsOneWidget);
  });

  testWidgets('settings occupy the main calendar chrome', (tester) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    store.markOnboardingSeen();
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: const AlmanacApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Список'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings-workspace')), findsOneWidget);
    expect(find.text('Профиль'), findsWidgets);
    expect(find.text('Календарь'), findsOneWidget);
    expect(find.text('Время'), findsOneWidget);
    expect(find.text('Данные'), findsOneWidget);
    expect(find.text('Сервер'), findsNothing);
    expect(find.text('Список'), findsNothing);
    expect(find.text('Неделя'), findsNothing);
    expect(find.text('Готово'), findsOneWidget);
    expect(find.text('Создать профиль'), findsOneWidget);
    expect(find.text('Этот календарь'), findsOneWidget);
    expect(find.text('Только на этом телефоне'), findsOneWidget);
    expect(find.text('Управление профилями'), findsNothing);
    expect(find.text('Участники'), findsNothing);
    expect(find.text('Синхронизация'), findsNothing);

    await tester.tap(find.text('Данные'));
    await tester.pumpAndSettle();
    expect(find.text('Язык'), findsOneWidget);

    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-workspace')), findsNothing);
    expect(find.text('Список'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.inbox_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('inbox-workspace')), findsOneWidget);
    expect(find.text('Готово'), findsOneWidget);
    expect(find.text('Без даты'), findsOneWidget);

    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('inbox-workspace')), findsNothing);
    expect(find.text('Список'), findsOneWidget);
  });

  testWidgets('data tab lays out at 360 with textScale 1.6 without overflow', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    const viewport = Size(360, 780);
    tester.view.physicalSize = Size(
      viewport.width * tester.view.devicePixelRatio,
      viewport.height * tester.view.devicePixelRatio,
    );
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          locale: const Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          scrollBehavior: const AlmanacScrollBehavior(),
          theme: buildAlmanacTheme(
            seedColor: Colors.blue,
            brightness: Brightness.light,
          ),
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => SettingsSheet.show(context),
                    child: const Text('open'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Данные'));
    await tester.pumpAndSettle();

    expect(find.text('Язык'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
