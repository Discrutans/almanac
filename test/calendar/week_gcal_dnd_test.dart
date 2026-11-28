import 'package:almanac/calendar/calendar_event_index.dart';
import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/event_time_utils.dart';
import 'package:almanac/calendar/widgets/chrome/date_cell.dart';
import 'package:almanac/calendar/widgets/week/week_camera.dart';
import 'package:almanac/calendar/widgets/week/week_carousel_snap_physics.dart';
import 'package:almanac/calendar/widgets/week/week_day_column.dart';
import 'package:almanac/calendar/widgets/week/week_drag_policy.dart';
import 'package:almanac/calendar/widgets/week/week_drop_hit_test.dart';
import 'package:almanac/calendar/widgets/week/week_grid_slot.dart';
import 'package:almanac/calendar/widgets/week/week_hour_axis.dart';
import 'package:almanac/calendar/widgets/week/week_move_controller.dart';
import 'package:almanac/calendar/widgets/week/week_move_scope.dart';
import 'package:almanac/calendar/widgets/week/week_move_types.dart';
import 'package:almanac/calendar/widgets/week/week_selection_frame.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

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
    theme: buildAlmanacTheme(seedColor: Colors.blue, brightness: Brightness.light),
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('fromTap snaps to a 1-hour hour cell', () {
    final slot = WeekGridSlot.fromTap(
      DateTime(2026, 9, 14),
      const TimeOfDay(hour: 11, minute: 10),
    );
    expect(slot.startMinutes, 11 * 60);
    expect(slot.endMinutes - slot.startMinutes, kWeekCreateDurationMinutes);
  });

  test('3-day lanes are a continuous tape without ghosts', () {
    final dates = [
      for (var i = 0; i < 9; i++) DateTime(2026, 6, 15).add(Duration(days: i)),
    ];
    final lanes = weekCarouselLanes(
      dates: dates,
      selectedDate: DateTime(2026, 6, 17),
      visibleDays: 3,
    );
    expect(lanes.every((lane) => !lane.ghost), isTrue);
  });

  test('7-day lanes are a continuous tape without ghosts', () {
    final dates = [
      for (var i = 0; i < 9; i++) DateTime(2026, 6, 15).add(Duration(days: i)),
    ];
    final nextWeek = weekCarouselLanes(
      dates: dates,
      selectedDate: DateTime(2026, 6, 17),
      visibleDays: 7,
      viewportStartIndex: 7,
    );
    expect(nextWeek.every((lane) => !lane.ghost), isTrue);
  });

  test('camera reveal left-aligns 7-day and 3-day', () {
    final start = WeekCamera(
      windowStart: DateTime(2026, 4, 20),
      columnWidth: 100,
      visibleDays: 7,
    );
    expect(start.offsetToRevealDayIndex(10), 1000);
    expect(
      WeekCamera(
        windowStart: DateTime(2026, 4, 20),
        columnWidth: 120,
        visibleDays: 3,
      ).offsetToRevealDayIndex(8),
      960,
    );
    expect(DateCellLayout.weekCarouselColumnWidth(360, visibleDays: 3), 120);
    expect(DateCellLayout.weekCarouselColumnWidth(360, visibleDays: 7), 360 / 7);
  });

  test('ghost drop commit is accepted', () {
    final event = AppEvent(
      id: 'e1',
      dateTimeRange: DateTimeRange(
        start: DateTime(2026, 9, 14, 10),
        end: DateTime(2026, 9, 14, 11),
      ),
      title: 'e1',
      startTime: '10:00',
      endTime: '11:00',
      color: Colors.teal,
    );
    final resolved = weekResolveDropCommit(
      event: event,
      target: WeekDropTarget(
        date: DateTime(2026, 9, 21),
        columnIndex: 6,
        columnCount: 14,
        ghost: true,
        minutesOfDay: 16 * 60,
      ),
    );
    expect(resolved.accepted, isTrue);
    expect(isSameCalendarDay(resolved.date, DateTime(2026, 9, 21)), isTrue);
    expect(resolved.startTime, const TimeOfDay(hour: 16, minute: 0));
  });

  testWidgets('tap empty cell selects 1 hour; other cell retargets', (
    tester,
  ) async {
    final day = DateTime(2026, 9, 14);
    final axis = WeekHourAxis.fromEvents(
      events: const [],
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
                  events: const [],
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

    final origin = tester.getTopLeft(find.byType(WeekDayColumn));
    await tester.tapAt(origin + Offset(40, axis.yForMinutes(10 * 60) + 8));
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(slot!.startMinutes, 10 * 60);
    expect(slot!.endMinutes, 11 * 60);
    expect(find.byKey(WeekSelectionFrame.bodyDragKey), findsOneWidget);

    await tester.tapAt(origin + Offset(40, axis.yForMinutes(10 * 60) + 8));
    await tester.pumpAndSettle();
    expect(slot!.startMinutes, 10 * 60);
    expect(slot!.endMinutes, 11 * 60);

    await tester.tapAt(origin + Offset(40, axis.yForMinutes(14 * 60) + 8));
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(slot!.startMinutes, 14 * 60);
    expect(slot!.endMinutes, 15 * 60);
  });

  testWidgets('slot body offers a hold-move candidate', (tester) async {
    final day = DateTime(2026, 9, 14);
    final axis = WeekHourAxis.fromEvents(
      events: const [],
      hideEmptyHours: false,
      expanded: true,
      hourHeight: 48,
    );
    WeekGridSlot? slot;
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
            child: StatefulBuilder(
              builder: (context, setState) {
                return WeekMoveScope(
                  controller: move,
                  child: WeekDayColumn(
                    date: day,
                    events: const [],
                    selected: true,
                    activeProfileId: 'default',
                    onEditEvent: (_) {},
                    axis: axis,
                    showHourLabels: false,
                    selectedSlot: slot,
                    onSelectedSlotChanged: (next) => setState(() => slot = next),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final origin = tester.getTopLeft(find.byType(WeekDayColumn));
    await tester.tapAt(origin + Offset(40, axis.yForMinutes(10 * 60) + 8));
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(find.byKey(WeekSelectionFrame.bodyDragKey), findsOneWidget);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(WeekSelectionFrame.bodyDragKey)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(move.hasPendingCandidate, isTrue);
    expect(move.pendingDelay, weekDragHoldImmediate);
    await gesture.up();
  });

  testWidgets('vertical pan on empty grid creates a longer slot', (tester) async {
    final day = DateTime(2026, 9, 14);
    final axis = WeekHourAxis.fromEvents(
      events: const [],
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
                  events: const [],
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

    final origin = tester.getTopLeft(find.byType(WeekDayColumn));
    final start = origin + Offset(40, axis.yForMinutes(10 * 60) + 8);
    final gesture = await tester.startGesture(
      start,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    await gesture.moveBy(Offset(0, 48 * 2));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(slot!.startMinutes, lessThanOrEqualTo(11 * 60));
    expect(slot!.endMinutes - slot!.startMinutes, greaterThan(60));
    expect(find.byKey(WeekSelectionFrame.bodyDragKey), findsOneWidget);
  });

  test('slot payload keeps the dragged duration', () {
    final payload = WeekMoveSlotPayload(
      WeekGridSlot(
        date: DateTime(2026, 9, 14),
        startMinutes: 10 * 60,
        endMinutes: 12 * 60,
      ),
    );
    expect(payload.slot.endMinutes - payload.slot.startMinutes, 120);
  });
}
