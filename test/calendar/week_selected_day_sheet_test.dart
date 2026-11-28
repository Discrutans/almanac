import 'package:almanac/app/app.dart';
import 'package:almanac/calendar/calendar_event_index.dart';
import 'package:almanac/calendar/widgets/chrome/calendar_top_nav_bar.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tap on selected week date opens the day events sheet', (
    tester,
  ) async {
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

    await tester.tap(find.text('Неделя'));
    await tester.pumpAndSettle();

    final today = calendarDayKey(DateTime.now());
    final strip = find.byKey(
      ValueKey('carousel-strip-${today.toIso8601String()}'),
    );
    expect(strip, findsOneWidget);

    await tester.tap(strip);
    await tester.pumpAndSettle();

    expect(find.text('Добавить'), findsWidgets);
    expect(find.text('Открыть неделю'), findsNothing);
    expect(find.text('События выбранной даты'), findsOneWidget);
  });

  Future<void> openTodayDayEvents(WidgetTester tester) async {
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

    await tester.tap(find.text('Неделя'));
    await tester.pumpAndSettle();

    final today = calendarDayKey(DateTime.now());
    await tester.tap(
      find.byKey(ValueKey('carousel-strip-${today.toIso8601String()}')),
    );
    await tester.pumpAndSettle();
    expect(find.text('События выбранной даты'), findsOneWidget);
  }

  testWidgets('swipe on the day title changes the selected date', (
    tester,
  ) async {
    await openTodayDayEvents(tester);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CalendarTopNavBar)),
    );
    final today = calendarDayKey(DateTime.now());
    final todayTitle = l10n.dayHeaderTitle(today);
    final nextTitle = l10n.dayHeaderTitle(today.add(const Duration(days: 1)));

    expect(find.text(todayTitle), findsOneWidget);

    await tester.fling(find.text(todayTitle), const Offset(-120, 0), 800);
    await tester.pumpAndSettle();

    expect(find.text(nextTitle), findsOneWidget);
    expect(find.text(todayTitle), findsNothing);
  });

  testWidgets('swipe on the day events list changes the selected date', (
    tester,
  ) async {
    await openTodayDayEvents(tester);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CalendarTopNavBar)),
    );
    final today = calendarDayKey(DateTime.now());
    final todayTitle = l10n.dayHeaderTitle(today);
    final previousTitle = l10n.dayHeaderTitle(
      today.subtract(const Duration(days: 1)),
    );

    expect(find.text(todayTitle), findsOneWidget);

    await tester.fling(
      find.byKey(const ValueKey('day-events-workspace')),
      const Offset(120, 0),
      800,
    );
    await tester.pumpAndSettle();

    expect(find.text(previousTitle), findsOneWidget);
    expect(find.text(todayTitle), findsNothing);
  });
}
