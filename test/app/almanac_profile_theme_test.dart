import 'package:almanac/app/app.dart';
import 'package:almanac/calendar/calendar_screen.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalDataStore> pumpApp(
    WidgetTester tester, {
    required Brightness platformBrightness,
  }) async {
    tester.platformDispatcher.platformBrightnessTestValue = platformBrightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    store.markOnboardingSeen();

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

  testWidgets('system theme is dark on first launch when the OS is dark', (
    tester,
  ) async {
    final store = await pumpApp(
      tester,
      platformBrightness: Brightness.dark,
    );

    expect(store.profileRepository.getActive().themeMode, ThemeMode.system);
    expect(
      Theme.of(tester.element(find.byType(CalendarScreen))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('system theme is light on first launch when the OS is light', (
    tester,
  ) async {
    final store = await pumpApp(
      tester,
      platformBrightness: Brightness.light,
    );

    expect(store.profileRepository.getActive().themeMode, ThemeMode.system);
    expect(
      Theme.of(tester.element(find.byType(CalendarScreen))).brightness,
      Brightness.light,
    );
  });
}
