import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/widgets/chrome/day_events_sheet.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/ui/almanac_scroll.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalender/kalender.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('day events sheet uses one primary scroller', (tester) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day, 8);
    for (var i = 0; i < 24; i++) {
      final start = day.add(Duration(minutes: i * 30));
      store.eventRepository.addEvent(
        profileId: 'default',
        event: AppEvent(
          id: 'day-$i',
          dateTimeRange: DateTimeRange(
            start: start,
            end: start.add(const Duration(minutes: 25)),
          ),
          title: 'Слот $i',
          startTime:
              '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}',
          endTime:
              '${start.add(const Duration(minutes: 25)).hour.toString().padLeft(2, '0')}:${start.add(const Duration(minutes: 25)).minute.toString().padLeft(2, '0')}',
          color: Colors.indigo,
        ),
      );
    }

    await tester.binding.setSurfaceSize(const Size(400, 800));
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
                    onPressed: () {
                      DayEventsSheet.show(
                        context: context,
                        date: day,
                        activeProfileId: 'default',
                        onEditEvent: (_) {},
                        onDeleteEvent: (_) async => true,
                        onCreateEvent: () {},
                        onEventUpdated: (_) {},
                        onOpenWeekView: () {},
                      );
                    },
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

    expect(find.text('Слот 0'), findsOneWidget);
    expect(find.byType(CustomScrollView), findsWidgets);

    final scrollables = find.byType(Scrollable);
    expect(scrollables, findsWidgets);
    await tester.drag(find.text('Слот 0'), const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
