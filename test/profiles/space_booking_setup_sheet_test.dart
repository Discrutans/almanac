import 'package:almanac/app/app.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/profiles/space_booking_setup_sheet.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<GlobalKey<SpaceBookingSetupSheetState>> pumpEmbeddedSetup(
  WidgetTester tester,
  LocalDataStore store,
) async {
  final key = GlobalKey<SpaceBookingSetupSheetState>();
  var tab = BookingSetupTab.service;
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
        theme: buildAlmanacTheme(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setLocal) {
              return Column(
                children: [
                  BookingSetupTabBar(
                    selected: tab,
                    onChanged: (value) => setLocal(() => tab = value),
                  ),
                  Expanded(
                    child: SpaceBookingSetupSheet(
                      key: key,
                      embedded: true,
                      tab: tab,
                      onTabChanged: (value) => setLocal(() => tab = value),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('setup sheet shows tabs and hydrates the saved service', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final cloud = store.localSpaceCloud;
    final space = await cloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
      ownerName: 'Мария',
    );
    await cloud.setServices(space.id, [
      SpaceService(
        id: 's1',
        title: 'Стрижка',
        durationMinutes: 45,
        cycleStartDate: DateTime(2026, 11, 26),
        workDays: 5,
        restDays: 2,
        slotStarts: const [10 * 60],
        formFields: const [SessionFormField(id: 'name', label: 'Имя')],
      ),
    ]);
    await cloud.setWorkWindows(space.id, const []);
    store.profileRepository.createProfile(
      name: 'Салон',
      kind: ProfileKind.booking,
      id: space.id,
    );
    store.profileRepository.setActive(space.id);

    await pumpEmbeddedSetup(tester, store);

    expect(find.byKey(SpaceBookingSetupSheet.addTileKey), findsOneWidget);
    expect(find.text('Стрижка'), findsOneWidget);
    expect(find.text('Как назвать запись?'), findsNothing);

    await tester.tap(find.text('Стрижка'));
    await tester.pumpAndSettle();

    expect(find.text('Редактировать услугу'), findsOneWidget);
    expect(find.text('Стрижка'), findsOneWidget);
    expect(find.text('Как назвать запись?'), findsOneWidget);

    await tester.tap(find.text('Окна'));
    await tester.pumpAndSettle();
    expect(find.text('Пауза, мин'), findsOneWidget);

    await tester.tap(find.text('Анкета'));
    await tester.pumpAndSettle();
    expect(find.text('Имя'), findsWidgets);
  });

  testWidgets('embedded setup fills the panel and keeps tabs in the toolbar', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final cloud = store.localSpaceCloud;
    final space = await cloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
      ownerName: 'Мария',
    );
    store.profileRepository.createProfile(
      name: 'Салон',
      kind: ProfileKind.booking,
      id: space.id,
    );
    store.profileRepository.setActive(space.id);

    var tab = BookingSetupTab.service;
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
          theme: buildAlmanacTheme(
            seedColor: Colors.blue,
            brightness: Brightness.light,
          ),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setLocal) {
                return Column(
                  children: [
                    BookingSetupTabBar(
                      selected: tab,
                      onChanged: (value) => setLocal(() => tab = value),
                    ),
                    Expanded(
                      child: SpaceBookingSetupSheet(
                        embedded: true,
                        tab: tab,
                        onTabChanged: (value) => setLocal(() => tab = value),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Запись'), findsNothing);
    expect(find.text('Готово'), findsNothing);
    expect(find.byKey(SpaceBookingSetupSheet.addTileKey), findsOneWidget);
    expect(find.text('Как назвать запись?'), findsNothing);

    await tester.tap(find.byKey(SpaceBookingSetupSheet.addTileKey));
    await tester.pumpAndSettle();

    expect(find.text('Новая услуга'), findsOneWidget);
    expect(find.text('Как назвать запись?'), findsOneWidget);
    expect(find.text('Услуга'), findsOneWidget);

    await tester.tap(find.text('Окна'));
    await tester.pumpAndSettle();
    expect(find.text('Пауза, мин'), findsOneWidget);
    expect(find.text('Как назвать запись?'), findsNothing);
  });

  testWidgets('create hub opens booking setup in calendar chrome', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    store.markOnboardingSeen();
    final profile = store.profileRepository.createProfile(
      name: 'Салон',
      kind: ProfileKind.booking,
    );
    store.profileRepository.setActive(profile.id);

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: const AlmanacApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(find.text('Что создать?'), findsOneWidget);

    await tester.tap(find.text('Услуга и окна записи'));
    await tester.pumpAndSettle();

    expect(find.text('Что создать?'), findsNothing);
    expect(
      find.byKey(const ValueKey('booking-setup-workspace')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('planning-workspace')), findsNothing);
    expect(find.byKey(SpaceBookingSetupSheet.addTileKey), findsOneWidget);
    expect(find.text('Как назвать запись?'), findsNothing);
    expect(find.text('Окна'), findsNothing);
    expect(find.text('Готово'), findsOneWidget);

    await tester.tap(find.byKey(SpaceBookingSetupSheet.addTileKey));
    await tester.pumpAndSettle();

    expect(find.text('Новая услуга'), findsOneWidget);
    expect(find.text('Услуга'), findsOneWidget);
    expect(find.text('Окна'), findsOneWidget);
    expect(find.text('Анкета'), findsOneWidget);
    expect(find.text('Как назвать запись?'), findsOneWidget);
    expect(find.text('Далее'), findsOneWidget);
    expect(find.text('Готово'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'Маникюр');
    await tester.tap(find.text('Далее'));
    await tester.pumpAndSettle();
    expect(find.text('Пауза, мин'), findsOneWidget);
    expect(find.text('Далее'), findsOneWidget);

    await tester.tap(find.text('Далее'));
    await tester.pumpAndSettle();
    expect(find.text('Имя'), findsWidgets);
    expect(find.text('Готово'), findsOneWidget);

    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(find.text('Маникюр'), findsOneWidget);
    expect(find.byKey(SpaceBookingSetupSheet.addTileKey), findsOneWidget);
    expect(find.text('Как назвать запись?'), findsNothing);
  });

  testWidgets('list shows cards, delete removes one, save keeps the other', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final cloud = store.localSpaceCloud;
    final space = await cloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
      ownerName: 'Мария',
    );
    await cloud.setServices(space.id, [
      SpaceService(
        id: 's1',
        title: 'Стрижка',
        durationMinutes: 45,
        cycleStartDate: DateTime(2026, 11, 26),
        workDays: 5,
        restDays: 2,
        slotStarts: const [10 * 60],
      ),
      SpaceService(
        id: 's2',
        title: 'Окрашивание',
        durationMinutes: 90,
        cycleStartDate: DateTime(2026, 11, 26),
        workDays: 5,
        restDays: 2,
        slotStarts: const [12 * 60],
      ),
    ]);
    store.profileRepository.createProfile(
      name: 'Салон',
      kind: ProfileKind.booking,
      id: space.id,
    );
    store.profileRepository.setActive(space.id);

    final key = await pumpEmbeddedSetup(tester, store);

    expect(find.text('Стрижка'), findsOneWidget);
    expect(find.text('Окрашивание'), findsOneWidget);

    final cutCard = find.byKey(SpaceBookingSetupSheet.serviceCardKey('s1'));
    await tester.tap(
      find.descendant(of: cutCard, matching: find.byTooltip('Удалить')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Удалить услугу?'), findsOneWidget);
    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();

    expect(find.text('Стрижка'), findsNothing);
    expect(find.text('Окрашивание'), findsOneWidget);
    expect(await cloud.services(space.id), hasLength(1));
    expect((await cloud.services(space.id)).single.id, 's2');

    await tester.tap(find.text('Добавить услугу'));
    await tester.pumpAndSettle();
    expect(find.text('Как назвать запись?'), findsOneWidget);
    await key.currentState!.submitForm();
    await tester.pumpAndSettle();
    expect(find.text('Как назвать запись?'), findsOneWidget);
    expect(find.text('Пауза, мин'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'Маникюр');
    await key.currentState!.submitForm();
    await tester.pumpAndSettle();
    expect(find.text('Пауза, мин'), findsOneWidget);

    await key.currentState!.submitForm();
    await tester.pumpAndSettle();
    expect(find.text('Имя'), findsWidgets);

    await key.currentState!.submitForm();
    await tester.pumpAndSettle();

    expect(find.text('Окрашивание'), findsOneWidget);
    expect(find.text('Маникюр'), findsOneWidget);
    expect(await cloud.services(space.id), hasLength(2));
  });

  testWidgets('editing a service still saves from the first step', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final cloud = store.localSpaceCloud;
    final space = await cloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
      ownerName: 'Мария',
    );
    await cloud.setServices(space.id, [
      SpaceService(
        id: 's1',
        title: 'Стрижка',
        durationMinutes: 45,
        cycleStartDate: DateTime(2026, 11, 26),
        workDays: 5,
        restDays: 2,
        slotStarts: const [10 * 60],
      ),
    ]);
    store.profileRepository.createProfile(
      name: 'Салон',
      kind: ProfileKind.booking,
      id: space.id,
    );
    store.profileRepository.setActive(space.id);

    final key = await pumpEmbeddedSetup(tester, store);
    await tester.tap(find.text('Стрижка'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Стрижка плюс');
    await key.currentState!.submitForm();
    await tester.pumpAndSettle();

    expect(find.text('Стрижка плюс'), findsOneWidget);
    expect(find.byKey(SpaceBookingSetupSheet.addTileKey), findsOneWidget);
    expect((await cloud.services(space.id)).single.title, 'Стрижка плюс');
  });
}
