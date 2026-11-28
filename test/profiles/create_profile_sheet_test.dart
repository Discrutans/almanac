import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/profiles/create_profile_sheet.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalDataStore> pumpSheet(
    WidgetTester tester, {
    LocalDataStore? store,
  }) async {
    final opened =
        store ?? await LocalDataStore.openInMemory(seedDemoData: false);
    opened.bindPersistence();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(opened)],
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
                    onPressed: () => CreateProfileSheet.show(context),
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
    return opened;
  }

  testWidgets('create profile starts with three choices and no YDB', (
    tester,
  ) async {
    await pumpSheet(tester);
    expect(find.text('Личный'), findsOneWidget);
    expect(find.text('Общий календарь'), findsOneWidget);
    expect(find.text('Календарь записи'), findsOneWidget);
    expect(find.text('Подключиться по ссылке'), findsOneWidget);
    expect(find.text('С облаком'), findsNothing);
    expect(find.text('Совместный'), findsNothing);
    expect(find.text('Profile ID владельца'), findsNothing);
    expect(find.text('Ссылка на базу YDB'), findsNothing);
  });

  testWidgets('personal path creates a local profile without server fields', (
    tester,
  ) async {
    final store = await pumpSheet(tester);
    await tester.tap(find.text('Личный'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Дом');
    await tester.tap(find.widgetWithText(FilledButton, 'Создать профиль'));
    await tester.pumpAndSettle();
    final created = store.profileRepository
        .getAll()
        .where((profile) => profile.name == 'Дом')
        .single;
    expect(created.kind, ProfileKind.personal);
    expect(created.role, ProfileRole.owner);
  });

  testWidgets('shared path opens space sheet without YDB', (tester) async {
    await pumpSheet(tester);
    await tester.tap(find.text('Общий календарь'));
    await tester.pumpAndSettle();
    expect(find.text('Облако недоступно.'), findsOneWidget);
    expect(find.text('Нужна подписка.'), findsNothing);
    expect(find.text('Поле анкеты'), findsNothing);
    expect(find.text('Один календарь на двух устройствах'), findsNothing);
    expect(find.text('Открыть консоль'), findsNothing);
    expect(find.text('Ссылка на базу YDB'), findsNothing);
    expect(find.text('URL сервера'), findsNothing);
  });

  testWidgets('existing shared calendar does not ask for a subscription', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.profileRepository.createProfile(
      name: 'Семья',
      kind: ProfileKind.collaborative,
    );
    await pumpSheet(tester, store: store);
    await tester.tap(find.text('Общий календарь'));
    await tester.pumpAndSettle();
    expect(find.text('Нужна подписка.'), findsNothing);
    expect(find.text('Общий календарь уже есть.'), findsOneWidget);
  });

  testWidgets('join path asks only for an Almanac invite paste', (
    tester,
  ) async {
    await pumpSheet(tester);
    await tester.tap(find.text('Подключиться по ссылке'));
    await tester.pumpAndSettle();
    expect(find.text('Ссылка-приглашение'), findsOneWidget);
    expect(find.text('Ссылка на базу YDB'), findsNothing);
    expect(find.text('URL сервера'), findsNothing);
    expect(find.text('API Key'), findsNothing);
    expect(find.text('Profile ID владельца'), findsNothing);
    await tester.tap(find.text('Показать поля'));
    await tester.pumpAndSettle();
    expect(find.textContaining('не ссылка-приглашение Almanac'), findsOneWidget);
    expect(find.text('Оформить подписку'), findsNothing);
    expect(find.text('Облако для записи и сбора людей'), findsNothing);
  });

  testWidgets('booking is on the first screen without a subscription', (
    tester,
  ) async {
    await pumpSheet(tester);
    expect(find.text('Календарь записи'), findsOneWidget);
    expect(find.text('Запись в облаке — по подписке.'), findsNothing);
  });
}
