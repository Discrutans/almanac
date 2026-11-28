import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:almanac/app/app.dart';
import 'package:almanac/calendar/views/year_view.dart';
import 'package:almanac/core/theme/almanac_tokens.dart';
import 'package:almanac/data/holidays/russian_holidays.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/state/app_providers.dart';

void main() {
  testWidgets('year view renders without layout errors', (tester) async {
    final store = await LocalDataStore.openInMemory();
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

    await tester.tap(find.text('Год'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('202'), findsWidgets);
  });

  testWidgets('year long-press opens day actions', (tester) async {
    final store = await LocalDataStore.openInMemory();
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

    await tester.tap(find.text('Год'));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('15').first);
    await tester.pumpAndSettle();

    expect(find.text('События дня'), findsOneWidget);
    expect(find.text('Создать…'), findsOneWidget);
  });

  testWidgets('year mini day cells are square', (tester) async {
    final store = await LocalDataStore.openInMemory();
    store.bindPersistence();
    store.markOnboardingSeen();

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: const AlmanacApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Год'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final sample = DateTime(now.year, now.month, 15);
    final box = tester.getRect(
      find.byKey(YearCalendarView.miniCellKey(sample)),
    );
    expect(box.width, closeTo(box.height, 1.5));
  });

  testWidgets('year weekday holiday uses day-off color', (tester) async {
    final store = await LocalDataStore.openInMemory();
    store.bindPersistence();
    store.markOnboardingSeen();

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDataStoreProvider.overrideWithValue(store)],
        child: const AlmanacApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Год'));
    await tester.pumpAndSettle();

    final year = DateTime.now().year;
    DateTime? sample;
    for (var month = 1; month <= 12; month++) {
      for (final holiday in RussianHolidays.inMonth(DateTime(year, month, 1))) {
        final date = DateTime(year, holiday.month, holiday.day);
        if (date.weekday != DateTime.saturday &&
            date.weekday != DateTime.sunday) {
          sample = date;
          break;
        }
      }
      if (sample != null) break;
    }
    expect(sample, isNotNull);

    final cell = find.byKey(YearCalendarView.miniCellKey(sample!));
    expect(cell, findsOneWidget);
    final text = tester.widget<Text>(
      find.descendant(of: cell, matching: find.text('${sample.day}')),
    );
    final scheme = Theme.of(tester.element(cell)).colorScheme;
    expect(text.style?.color, AlmanacColors.of(scheme).weekend);
  });
}
