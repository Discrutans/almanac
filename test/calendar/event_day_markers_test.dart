import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/event_profile_visual.dart';
import 'package:almanac/calendar/widgets/chrome/event_day_markers.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/core/theme/almanac_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AppEvent _event(
  int index, {
  CalendarEntryKind kind = CalendarEntryKind.event,
  CalendarEntrySource? source,
}) {
  return AppEvent(
    id: 'e$index',
    dateTimeRange: DateTimeRange(
      start: DateTime(2026, 9, 9, 10 + index),
      end: DateTime(2026, 9, 9, 11 + index),
    ),
    title: 'Event $index',
    startTime: '10:00',
    endTime: '11:00',
    color: Colors.teal,
    kind: kind,
    explicitEntrySource: source,
  );
}

void main() {
  test('month dots leave room for overflow label', () {
    final band = eventDayMarkersBandHeight(
      compact: false,
      style: EventDayMarkerStyle.dots,
    );
    expect(band, greaterThanOrEqualTo(eventDotMarkerSize(compact: false)));
    expect(
      band,
      greaterThanOrEqualTo(eventDotOverflowFontSize(compact: false)),
    );
    expect(eventDotMarkerSize(compact: false), greaterThanOrEqualTo(8));
  });

  testWidgets('dot markers show how many extra events remain', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAlmanacTheme(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        home: Scaffold(
          body: Center(
            child: EventDayMarkers(
              events: List.generate(7, _event),
              maxVisible: 3,
              style: EventDayMarkerStyle.dots,
              showOverflowCount: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('+4'), findsOneWidget);
    expect(find.text('+'), findsNothing);
  });

  testWidgets('dot markers hide overflow when everything fits', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAlmanacTheme(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        home: Scaffold(
          body: Center(
            child: EventDayMarkers(
              events: List.generate(3, _event),
              maxVisible: 3,
              style: EventDayMarkerStyle.dots,
              showOverflowCount: true,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('+'), findsNothing);
  });

  test('marker icon follows entry kind', () {
    final event = _event(0);
    final note = _event(1, kind: CalendarEntryKind.note);
    final checklist = _event(2, kind: CalendarEntryKind.checklist);
    final goal = _event(3, kind: CalendarEntryKind.savingsGoal);
    final shift = _event(4, source: CalendarEntrySource.scheduleGenerated);

    expect(eventDayMarkerIconFor(event), Icons.event_outlined);
    expect(eventDayMarkerIconFor(note), Icons.sticky_note_2_outlined);
    expect(eventDayMarkerIconFor(checklist), Icons.checklist_rtl_outlined);
    expect(eventDayMarkerIconFor(goal), Icons.savings_outlined);
    expect(eventDayMarkerIconFor(shift), Icons.event_outlined);
  });

  testWidgets('month markers show a distinct icon per entry kind', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAlmanacTheme(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        home: Scaffold(
          body: Center(
            child: EventDayMarkers(
              events: [
                _event(0),
                _event(1, kind: CalendarEntryKind.note),
                _event(2, kind: CalendarEntryKind.checklist),
              ],
              maxVisible: 3,
              style: EventDayMarkerStyle.dots,
              showOverflowCount: true,
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('event-icon-event-e0')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-icon-note-e1')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('event-icon-checklist-e2')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.event_outlined), findsOneWidget);
    expect(find.byIcon(Icons.sticky_note_2_outlined), findsOneWidget);
    expect(find.byIcon(Icons.checklist_rtl_outlined), findsOneWidget);
  });

  test('visible markers prefer one of each kind before duplicates', () {
    final ordered = [
      _event(0, kind: CalendarEntryKind.checklist),
      _event(1, kind: CalendarEntryKind.checklist),
      _event(2, kind: CalendarEntryKind.checklist),
      _event(3, kind: CalendarEntryKind.event),
      _event(4, kind: CalendarEntryKind.note),
    ];
    final visible = selectVisibleDayMarkers(ordered, 3);
    expect(visible.map(eventDayMarkerKindKey).toList(), [
      'checklist',
      'event',
      'note',
    ]);
  });

  test('work schedule marker keeps chosen blue instead of profile accent', () {
    const scheduleBlue = Color(0xFF2196F3);
    final shift = AppEvent(
      id: 'shift',
      dateTimeRange: DateTimeRange(
        start: DateTime(2026, 10, 28, 8),
        end: DateTime(2026, 10, 28, 17),
      ),
      title: 'Смена',
      startTime: '08:00',
      endTime: '17:00',
      color: scheduleBlue,
      explicitEntrySource: CalendarEntrySource.scheduleGenerated,
    );
    expect(
      eventMarkerColor(
        shift,
        'default',
        accentEnd: AlmanacBrand.accentEnd,
      ).toARGB32(),
      scheduleBlue.toARGB32(),
    );
  });
}
