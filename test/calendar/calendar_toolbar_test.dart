import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/widgets/chrome/calendar_toolbar.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/state/app_providers.dart';
import 'package:almanac/state/calendar_navigation_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

AppEvent _juneEvent() {
  return AppEvent(
    id: 'e1',
    dateTimeRange: DateTimeRange(
      start: DateTime(2026, 6, 10, 9),
      end: DateTime(2026, 6, 10, 10),
    ),
    title: 'Meeting',
    startTime: '09:00',
    endTime: '10:00',
    color: Colors.blue,
  );
}

class _FixedNavigationNotifier extends CalendarNavigationNotifier {
  _FixedNavigationNotifier(this.initial);

  final CalendarNavigationState initial;

  @override
  CalendarNavigationState build() => initial;
}

Future<void> _pumpToolbar(
  WidgetTester tester, {
  required bool agendaBoard,
}) async {
  final store = await LocalDataStore.openInMemory(seedDemoData: false);
  await tester.binding.setSurfaceSize(const Size(400, 200));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localDataStoreProvider.overrideWithValue(store),
        calendarNavigationProvider.overrideWith(
          () => _FixedNavigationNotifier(
            CalendarNavigationState(
              mode: CalendarMode.agenda,
              focusedMonth: DateTime(2026, 6, 1),
              selectedDate: DateTime(2026, 6, 10),
            ),
          ),
        ),
      ],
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
          body: CalendarToolbar(
            mode: CalendarMode.agenda,
            onModeChanged: (_) {},
            events: [_juneEvent()],
            agendaBoard: agendaBoard,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('agenda list shows collapse when the month has events', (
    tester,
  ) async {
    await _pumpToolbar(tester, agendaBoard: false);
    expect(find.byIcon(Icons.unfold_less_rounded), findsOneWidget);
    expect(find.text('Список'), findsOneWidget);
    expect(find.text('Доска'), findsNothing);
  });

  testWidgets('agenda board hides collapse even when the month has events', (
    tester,
  ) async {
    await _pumpToolbar(tester, agendaBoard: true);
    expect(find.byIcon(Icons.unfold_less_rounded), findsNothing);
    expect(find.byIcon(Icons.unfold_more_rounded), findsNothing);
    expect(find.text('Доска'), findsOneWidget);
    expect(find.text('Список'), findsNothing);
  });

  testWidgets('reselecting agenda toggles list and board labels', (
    tester,
  ) async {
    final store = await LocalDataStore.openInMemory(seedDemoData: false);
    await tester.binding.setSurfaceSize(const Size(400, 200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localDataStoreProvider.overrideWithValue(store),
          calendarNavigationProvider.overrideWith(
            () => _FixedNavigationNotifier(
              CalendarNavigationState(
                mode: CalendarMode.agenda,
                focusedMonth: DateTime(2026, 6, 1),
                selectedDate: DateTime(2026, 6, 10),
              ),
            ),
          ),
        ],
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
            body: Consumer(
              builder: (context, ref, _) {
                ref.watch(weekGridPrefsRevisionProvider);
                return CalendarToolbar(
                  mode: CalendarMode.agenda,
                  onModeChanged: (_) {},
                  events: [_juneEvent()],
                  agendaBoard: store.agendaBoard,
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Список'), findsOneWidget);
    await tester.tap(find.text('Список'));
    await tester.pumpAndSettle();
    expect(store.agendaBoard, isTrue);
    expect(find.text('Доска'), findsOneWidget);
    expect(find.text('Список'), findsNothing);

    await tester.tap(find.text('Доска'));
    await tester.pumpAndSettle();
    expect(store.agendaBoard, isFalse);
    expect(find.text('Список'), findsOneWidget);
  });
}
