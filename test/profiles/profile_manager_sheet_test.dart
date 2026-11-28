import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/ui/almanac_avatar.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/profiles/profile_manager_sheet.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpManager(WidgetTester tester, LocalDataStore store) async {
    await tester.binding.setSurfaceSize(const Size(400, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => ProfileManagerSheet.show(context),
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
  }

  testWidgets(
    'personal profile lists calendars then create then this calendar',
    (tester) async {
      final store = await LocalDataStore.openInMemory(seedDemoData: false);
      store.bindPersistence();
      await pumpManager(tester, store);

      expect(find.text('Календари'), findsOneWidget);
      expect(find.text('Личный'), findsWidgets);
      expect(find.text('Создать профиль'), findsOneWidget);
      expect(find.text('Этот календарь'), findsOneWidget);
      expect(find.text('Только на этом телефоне'), findsOneWidget);
      expect(find.text('Облако'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Создать профиль')).dy,
        lessThan(tester.getTopLeft(find.text('Этот календарь')).dy),
      );
      expect(find.text('Пригласить ссылкой'), findsNothing);
      expect(find.text('Участники'), findsNothing);
      expect(find.text('Анкета'), findsNothing);
      expect(find.text('С облаком'), findsNothing);
      expect(find.text('Облако для записи и сбора людей'), findsNothing);
      expect(find.text('Собрать людей'), findsNothing);
    },
  );

  testWidgets('selected shared calendar shows invite and join field', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final space = await store.localSpaceCloud.createSpace(
      name: 'Семья',
      kind: ProfileKind.collaborative,
    );
    store.profileRepository.createProfile(
      name: space.name,
      kind: space.kind,
      id: space.id,
    );
    store.profileRepository.setActive(space.id);
    await pumpManager(tester, store);

    expect(find.text('Семья'), findsWidgets);
    expect(find.text('Этот календарь'), findsOneWidget);
    expect(find.text('Участники'), findsOneWidget);
    expect(find.text('Приглашение'), findsOneWidget);
    expect(find.text('Пригласить ссылкой'), findsOneWidget);
    expect(find.text('Анкета'), findsOneWidget);
    expect(find.text('Только просмотр'), findsOneWidget);
    expect(find.text('Поле анкеты'), findsNothing);
    expect(find.text('Собрать людей'), findsNothing);
    expect(find.text('Создать календарь'), findsNothing);
    expect(find.text('Только на этом телефоне'), findsNothing);
    expect(find.text('Новый тип записи'), findsNothing);
    expect(find.text('Создать профиль'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Создать профиль')).dy,
      lessThan(tester.getTopLeft(find.text('Участники')).dy),
    );
  });

  testWidgets('profile avatars use each calendar accent, not seed blue', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    const workAccent = Color(0xFFFF5722);
    const homeAccent = Color(0xFF009688);
    final home = store.profileRepository.getAll().single;
    store.profileRepository.updateProfile(
      home.copyWith(accentColor: homeAccent),
    );
    final work = store.profileRepository.createProfile(name: 'Работа');
    store.profileRepository.updateProfile(
      work.copyWith(accentColor: workAccent),
    );
    await pumpManager(tester, store);

    final avatars = tester
        .widgetList<AlmanacProfileAvatar>(find.byType(AlmanacProfileAvatar))
        .toList();
    expect(
      avatars.map((avatar) => avatar.seedColor.toARGB32()),
      containsAll(<int>[homeAccent.toARGB32(), workAccent.toARGB32()]),
    );
    expect(
      avatars.map((avatar) => avatar.seedColor.toARGB32()),
      isNot(contains(Colors.blue.toARGB32())),
    );
  });

  testWidgets('selected booking calendar shows hours setup', (tester) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final space = await store.localSpaceCloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
    );
    store.profileRepository.createProfile(
      name: space.name,
      kind: space.kind,
      id: space.id,
    );
    store.profileRepository.setActive(space.id);
    await pumpManager(tester, store);

    expect(find.text('Салон'), findsWidgets);
    expect(find.text('Участники'), findsOneWidget);
    expect(find.text('Приглашение'), findsOneWidget);
    expect(find.text('Пригласить ссылкой'), findsOneWidget);
    expect(find.text('Анкета'), findsOneWidget);
    expect(find.text('Запись клиентов'), findsOneWidget);
    expect(find.text('Только просмотр'), findsNothing);
    expect(find.text('Новый тип записи'), findsOneWidget);
    expect(find.text('Создать профиль'), findsOneWidget);
  });
}
