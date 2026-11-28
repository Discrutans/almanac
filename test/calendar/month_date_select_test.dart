import 'package:almanac/calendar/calendar_event_index.dart';
import 'package:almanac/calendar/views/month_view.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first month tap selects the day without opening a sheet', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var selected = DateTime(2026, 10, 1);
    var openedSheet = 0;
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    store.bindPersistence();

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
            builder: (context, setState) {
              return MonthCalendarView(
                focusedMonth: DateTime(2026, 10, 1),
                selectedDate: selected,
                events: const [],
                activeProfileId: 'default',
                onDateSelected: (date) {
                  if (isSameCalendarDay(selected, date)) {
                    openedSheet++;
                  } else {
                    setState(() => selected = date);
                  }
                },
              );
            },
          ),
        ),
      ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('22'));
    await tester.pumpAndSettle();
    expect(openedSheet, 0);
    expect(selected.day, 22);

    await tester.tap(find.text('22'));
    await tester.pumpAndSettle();
    expect(openedSheet, 1);
  });
}
