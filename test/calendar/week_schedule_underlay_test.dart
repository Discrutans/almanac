import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/widgets/week/week_day_column.dart';
import 'package:almanac/calendar/widgets/week/week_grid_slot.dart';
import 'package:almanac/calendar/widgets/week/week_hour_axis.dart';
import 'package:almanac/calendar/widgets/week/week_hour_event_tile.dart';
import 'package:almanac/calendar/widgets/week/week_move_controller.dart';
import 'package:almanac/calendar/widgets/week/week_move_scope.dart';
import 'package:almanac/calendar/widgets/week/week_selection_frame.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

AppEvent _shift(DateTime day) {
  return AppEvent(
    id: 'schedule-1-${day.millisecondsSinceEpoch}',
    dateTimeRange: DateTimeRange(
      start: DateTime(day.year, day.month, day.day, 10),
      end: DateTime(day.year, day.month, day.day, 14),
    ),
    title: 'Смена',
    startTime: '10:00',
    endTime: '14:00',
    color: Colors.blue,
    seriesId: 'schedule-1',
    explicitEntrySource: CalendarEntrySource.scheduleGenerated,
  );
}

AppEvent _personal(DateTime day) {
  return AppEvent(
    id: 'personal-1',
    dateTimeRange: DateTimeRange(
      start: DateTime(day.year, day.month, day.day, 11),
      end: DateTime(day.year, day.month, day.day, 12),
    ),
    title: 'Встреча',
    startTime: '11:00',
    endTime: '12:00',
    color: Colors.teal,
  );
}

Widget _app({required Widget home}) {
  return MaterialApp(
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
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tap on a shift band creates a slot', (tester) async {
    final day = DateTime(2026, 9, 14);
    final shift = _shift(day);
    final axis = WeekHourAxis.fromEvents(
      events: [shift],
      hideEmptyHours: false,
      expanded: true,
      hourHeight: 48,
    );
    WeekGridSlot? slot;
    await tester.binding.setSurfaceSize(Size(240, axis.totalHeight + 40));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: axis.totalHeight,
            child: StatefulBuilder(
              builder: (context, setState) {
                return WeekDayColumn(
                  date: day,
                  events: [shift],
                  selected: true,
                  activeProfileId: 'default',
                  onEditEvent: (_) {},
                  axis: axis,
                  showHourLabels: false,
                  selectedSlot: slot,
                  onSelectedSlotChanged: (next) => setState(() => slot = next),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(ValueKey('week-schedule-band-${shift.id}-0')),
      findsOneWidget,
    );
    expect(find.text('Смена'), findsNothing);
    expect(find.text('10:00'), findsNothing);
    expect(find.text('14:00'), findsNothing);

    final origin = tester.getTopLeft(find.byType(WeekDayColumn));
    await tester.tapAt(origin + Offset(40, axis.yForMinutes(10 * 60) + 8));
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(slot!.startMinutes, 10 * 60);
    expect(slot!.endMinutes, 11 * 60);
    expect(find.byKey(WeekSelectionFrame.frameKey), findsOneWidget);
  });

  testWidgets('dragging a shift band does not offer a move candidate', (
    tester,
  ) async {
    final day = DateTime(2026, 9, 14);
    final shift = _shift(day);
    final axis = WeekHourAxis.fromEvents(
      events: [shift],
      hideEmptyHours: false,
      expanded: true,
      hourHeight: 48,
    );
    final move = WeekMoveController(resolveTarget: (_) => null);
    addTearDown(move.dispose);
    await tester.binding.setSurfaceSize(Size(240, axis.totalHeight + 40));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: axis.totalHeight,
            child: WeekMoveScope(
              controller: move,
              child: WeekDayColumn(
                date: day,
                events: [shift],
                selected: true,
                activeProfileId: 'default',
                onEditEvent: (_) {},
                axis: axis,
                showHourLabels: false,
                moveEnabled: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(ValueKey('week-schedule-band-${shift.id}-0')),
      findsOneWidget,
    );
    final origin = tester.getTopLeft(find.byType(WeekDayColumn));
    final start = origin + Offset(40, axis.yForMinutes(10 * 60) + 8);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, 48));
    await tester.pump();
    expect(move.hasPendingCandidate, isFalse);
    expect(move.active, isFalse);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('week-schedule-band-${shift.id}-0')),
      findsOneWidget,
    );
  });

  testWidgets('personal event on top of a shift still receives taps', (
    tester,
  ) async {
    final day = DateTime(2026, 9, 14);
    final shift = _shift(day);
    final personal = _personal(day);
    final axis = WeekHourAxis.fromEvents(
      events: [shift, personal],
      hideEmptyHours: false,
      expanded: true,
      hourHeight: 48,
    );
    AppEvent? edited;
    await tester.binding.setSurfaceSize(Size(240, axis.totalHeight + 40));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: axis.totalHeight,
            child: WeekDayColumn(
              date: day,
              events: [shift, personal],
              selected: true,
              activeProfileId: 'default',
              onEditEvent: (event) => edited = event,
              axis: axis,
              showHourLabels: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('11:00 -'));
    await tester.pumpAndSettle();

    expect(edited?.id, personal.id);
    expect(find.byType(WeekHourEventTile), findsWidgets);
  });
}
