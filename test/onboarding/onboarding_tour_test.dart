import 'package:almanac/app/app.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/onboarding/onboarding_keys.dart';
import 'package:almanac/onboarding/onboarding_slides.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalDataStore> pumpApp(
    WidgetTester tester, {
    required LocalDataStore store,
  }) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: const AlmanacApp(),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('first launch shows the usage tour on the live calendar', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();

    await pumpApp(tester, store: store);

    expect(find.byKey(OnboardingKeys.skip), findsOneWidget);
    expect(find.byKey(OnboardingKeys.overlay), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-tour-sheet')), findsNothing);
    expect(find.text('Виды'), findsWidgets);
    expect(find.byKey(OnboardingKeys.modes), findsOneWidget);
    expect(find.byKey(OnboardingKeys.createBar), findsOneWidget);
    expect(find.byKey(OnboardingKeys.inbox), findsOneWidget);
    expect(store.onboardingSeen, isFalse);

    await tester.tap(find.byKey(OnboardingKeys.skip));
    await tester.pumpAndSettle();

    expect(find.byKey(OnboardingKeys.skip), findsNothing);
    expect(find.byKey(OnboardingKeys.overlay), findsNothing);
    expect(store.onboardingSeen, isTrue);
    expect(find.text('Месяц'), findsOneWidget);
  });

  testWidgets('first launch next reaches the last slide', (tester) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();

    await pumpApp(tester, store: store);

    expect(find.byKey(OnboardingKeys.next), findsOneWidget);
    final steps =
        onboardingSlides(AppLocalizations(const Locale('ru'))).length - 1;

    for (var i = 0; i < steps; i++) {
      await tester.tap(find.byKey(OnboardingKeys.next));
      await tester.pumpAndSettle();
    }

    expect(find.byKey(OnboardingKeys.done), findsOneWidget);
    expect(find.text('Профили'), findsOneWidget);
    expect(find.byKey(OnboardingKeys.settings), findsOneWidget);

    await tester.tap(find.byKey(OnboardingKeys.done));
    await tester.pumpAndSettle();

    expect(find.byKey(OnboardingKeys.overlay), findsNothing);
    expect(store.onboardingSeen, isTrue);
  });

  testWidgets('settings hints play on the live calendar without a dialog', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    store.markOnboardingSeen();

    await pumpApp(tester, store: store);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Данные'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Подсказки'));
    await tester.pumpAndSettle();

    expect(find.byKey(OnboardingKeys.skip), findsOneWidget);
    expect(find.byKey(OnboardingKeys.overlay), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byKey(const ValueKey('onboarding-hints-dialog')), findsNothing);
    expect(find.byKey(const ValueKey('onboarding-tour-sheet')), findsNothing);
    expect(find.text('Виды'), findsOneWidget);
    expect(find.byKey(OnboardingKeys.modes), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-workspace')), findsNothing);

    await tester.tap(find.byKey(OnboardingKeys.skip));
    await tester.pumpAndSettle();

    expect(find.byKey(OnboardingKeys.skip), findsNothing);
    expect(find.byKey(OnboardingKeys.overlay), findsNothing);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Данные'));
    await tester.pumpAndSettle();
    expect(find.text('Подсказки'), findsOneWidget);
  });

  testWidgets('coach overlay highlights real chrome keys', (tester) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();

    await pumpApp(tester, store: store);

    expect(find.byKey(OnboardingKeys.overlay), findsOneWidget);
    expect(find.byKey(OnboardingKeys.modes), findsOneWidget);
    expect(find.byKey(OnboardingKeys.createBar), findsOneWidget);
    expect(find.byKey(OnboardingKeys.inbox), findsOneWidget);
    expect(find.byKey(OnboardingKeys.settings), findsOneWidget);
    expect(find.byKey(OnboardingKeys.body), findsOneWidget);

    await tester.tap(find.byKey(OnboardingKeys.next));
    await tester.pumpAndSettle();
    expect(find.byKey(OnboardingKeys.body), findsOneWidget);

    await tester.tap(find.byKey(OnboardingKeys.next));
    await tester.pumpAndSettle();
    expect(find.byKey(OnboardingKeys.body), findsOneWidget);
    expect(find.text('Неделя'), findsWidgets);
    expect(find.text('Зажать и перенести'), findsOneWidget);
  });

  testWidgets('inbox and settings steps spotlight the open panel', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();

    await pumpApp(tester, store: store);

    final slides = onboardingSlides(AppLocalizations(const Locale('ru')));
    final inboxIndex = slides.indexWhere(
      (slide) => slide.focus == OnboardingFocus.inbox,
    );
    final settingsIndex = slides.indexWhere(
      (slide) => slide.focus == OnboardingFocus.settings,
    );
    expect(inboxIndex, greaterThan(0));
    expect(settingsIndex, greaterThan(inboxIndex));

    for (var i = 0; i < inboxIndex; i++) {
      await tester.tap(find.byKey(OnboardingKeys.next));
      await tester.pumpAndSettle();
    }
    expect(find.text('Входящие'), findsWidgets);
    expect(find.byKey(OnboardingKeys.inboxBody), findsOneWidget);

    for (var i = inboxIndex; i < settingsIndex; i++) {
      await tester.tap(find.byKey(OnboardingKeys.next));
      await tester.pumpAndSettle();
    }
    expect(find.text('Профили'), findsOneWidget);
    expect(find.byKey(OnboardingKeys.settingsBody), findsOneWidget);
  });
}
