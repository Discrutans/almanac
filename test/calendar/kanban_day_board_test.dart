import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/views/kanban/kanban_board_logic.dart';
import 'package:almanac/calendar/views/kanban/kanban_day_board.dart';
import 'package:almanac/calendar/widgets/chrome/calendar_period_swipe.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalender/kalender.dart';

AppEvent _event({
  required String id,
  required DateTime date,
  EventBoardStatus status = EventBoardStatus.todo,
  int sortIndex = 0,
  CalendarEntrySource? source,
}) {
  return AppEvent(
    id: id,
    dateTimeRange: DateTimeRange(
      start: DateTime(date.year, date.month, date.day, 9 + sortIndex),
      end: DateTime(date.year, date.month, date.day, 10 + sortIndex),
    ),
    title: id,
    startTime: '09:00',
    endTime: '10:00',
    color: Colors.teal,
    boardStatus: status,
    boardSortIndex: sortIndex,
    explicitEntrySource: source,
    interaction: EventInteraction.allowNone(),
  );
}

Widget _app(Widget home) {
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
  final day = DateTime(2026, 6, 15);
  final nextDay = DateTime(2026, 6, 16);

  test('drop todo to doing writes status and reindexes', () {
    final events = [
      _event(id: 'a', date: day, sortIndex: 0),
      _event(id: 'b', date: day, sortIndex: 1),
    ];
    final changed = kanbanMovedEvents(
      dayEvents: events,
      eventId: 'a',
      toStatus: EventBoardStatus.doing,
      toIndex: 0,
    );
    expect(changed, hasLength(2));
    final byId = {for (final event in changed) event.id: event};
    expect(byId['a']!.boardStatus, EventBoardStatus.doing);
    expect(byId['a']!.boardSortIndex, 0);
    expect(byId['b']!.boardStatus, EventBoardStatus.todo);
    expect(byId['b']!.boardSortIndex, 0);
  });

  test('reorder in column changes sort index', () {
    final events = [
      _event(id: 'a', date: day, sortIndex: 0),
      _event(id: 'b', date: day, sortIndex: 1),
      _event(id: 'c', date: day, sortIndex: 2),
    ];
    final changed = kanbanMovedEvents(
      dayEvents: events,
      eventId: 'c',
      toStatus: EventBoardStatus.todo,
      toIndex: 0,
    );
    expect(
      changed.map((event) => '${event.id}:${event.boardSortIndex}').toList(),
      ['c:0', 'a:1', 'b:2'],
    );
  });

  test('work schedule is visualization and stays off the board', () {
    final shift = _event(
      id: 'shift',
      date: day,
      source: CalendarEntrySource.scheduleGenerated,
    );
    final personal = _event(id: 'task', date: day);
    final shown = kanbanEventsOnDate([shift, personal], day);
    expect(shown.map((event) => event.id), ['task']);
  });

  test('guest events cannot be dragged', () {
    final guest = _event(
      id: 'g',
      date: day,
      source: CalendarEntrySource.guestCalendar,
    );
    expect(kanbanEventCanDrag(guest), isFalse);
    expect(
      kanbanMovedEvents(
        dayEvents: [guest],
        eventId: 'g',
        toStatus: EventBoardStatus.done,
        toIndex: 0,
      ),
      isEmpty,
    );
  });

  testWidgets('board shows selected day cards in To do', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _app(
        Scaffold(
          body: KanbanDayBoard(
            date: day,
            events: [
              _event(id: 'today-card', date: day),
              _event(id: 'tomorrow-card', date: nextDay),
            ],
            activeProfileId: 'default',
            onEditEvent: (_) {},
            onEventUpdated: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('К выполнению'), findsOneWidget);
    expect(find.text('В работе'), findsOneWidget);
    expect(find.text('Готово'), findsOneWidget);
    expect(find.text('Событие'), findsWidgets);
    expect(find.text('today-card'), findsOneWidget);
    expect(find.text('tomorrow-card'), findsNothing);
    expect(find.text('09:00–10:00'), findsOneWidget);
  });

  testWidgets('arrows changing the date show the next day cards', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var selected = day;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return KanbanDayBoard(
                date: selected,
                events: [
                  _event(id: 'today-card', date: day),
                  _event(id: 'tomorrow-card', date: nextDay),
                ],
                activeProfileId: 'default',
                onEditEvent: (_) {},
                onEventUpdated: (_) {},
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('today-card'), findsOneWidget);

    selected = nextDay;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: KanbanDayBoard(
            date: selected,
            events: [
              _event(id: 'today-card', date: day),
              _event(id: 'tomorrow-card', date: nextDay),
            ],
            activeProfileId: 'default',
            onEditEvent: (_) {},
            onEventUpdated: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('today-card'), findsNothing);
    expect(find.text('tomorrow-card'), findsOneWidget);
  });

  testWidgets('horizontal swipe on the board changes the day', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var selected = day;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return CalendarPeriodSwipeDetector(
                onPrevious: () => setState(
                  () => selected = selected.subtract(const Duration(days: 1)),
                ),
                onNext: () => setState(() => selected = nextDay),
                child: KanbanDayBoard(
                  date: selected,
                  events: [
                    _event(id: 'today-card', date: day),
                    _event(id: 'tomorrow-card', date: nextDay),
                  ],
                  activeProfileId: 'default',
                  onEditEvent: (_) {},
                  onEventUpdated: (_) {},
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('today-card'), findsOneWidget);

    await tester.fling(
      find.byKey(KanbanDayBoard.doingColumnKey),
      const Offset(-120, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(find.text('today-card'), findsNothing);
    expect(find.text('tomorrow-card'), findsOneWidget);
  });

  testWidgets('card wraps title and hides checklist rows', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _app(
        Scaffold(
          body: KanbanDayBoard(
            date: day,
            events: [
              AppEvent(
                id: 'checklist-card',
                dateTimeRange: DateTimeRange(
                  start: DateTime(2026, 6, 15, 9),
                  end: DateTime(2026, 6, 15, 10),
                ),
                title: 'Полный заголовок без обрезки',
                startTime: '09:00',
                endTime: '10:00',
                color: Colors.teal,
                kind: CalendarEntryKind.checklist,
                checklist: const [
                  ChecklistItem(id: '1', title: 'пружина'),
                  ChecklistItem(id: '2', title: 'пурпур'),
                ],
                interaction: EventInteraction.allowNone(),
              ),
            ],
            activeProfileId: 'default',
            onEditEvent: (_) {},
            onEventUpdated: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final title = tester.widget<Text>(
      find.text('Полный заголовок без обрезки'),
    );
    expect(title.maxLines, 4);
    expect(title.overflow, isNot(TextOverflow.ellipsis));
    expect(title.softWrap, isTrue);
    expect(find.text('пружина'), findsOneWidget);
    expect(find.text('пурпур'), findsNothing);
    expect(find.text('Чек-лист'), findsOneWidget);
    expect(find.text('0/2'), findsOneWidget);
    expect(find.text('Пропуск'), findsNothing);
  });

  testWidgets('dropping a card onto Doing writes status', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var events = [_event(id: 'move-me', date: day)];
    List<AppEvent>? batch;

    await tester.pumpWidget(
      _app(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return KanbanDayBoard(
                date: day,
                events: events,
                activeProfileId: 'default',
                onEditEvent: (_) {},
                onEventUpdated: (_) {},
                onEventsUpdated: (changed) {
                  batch = changed;
                  setState(() {
                    final byId = {for (final event in changed) event.id: event};
                    events = [
                      for (final event in events) byId[event.id] ?? event,
                    ];
                  });
                },
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final start = tester.getCenter(find.text('move-me'));
    final target = tester.getCenter(find.byKey(KanbanDayBoard.doingColumnKey));
    final gesture = await tester.startGesture(start);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveTo(target);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(batch, isNotNull);
    expect(
      batch!.any(
        (event) =>
            event.id == 'move-me' &&
            event.boardStatus == EventBoardStatus.doing,
      ),
      isTrue,
    );
  });

  testWidgets('phone long-press drag records source vs feedback width', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _app(
        Scaffold(
          body: KanbanDayBoard(
            date: day,
            events: [_event(id: 'narrow-card', date: day)],
            activeProfileId: 'default',
            onEditEvent: (_) {},
            onEventUpdated: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final source = tester.getSize(
      find.byKey(KanbanDayBoard.cardKey('narrow-card')),
    );
    expect(source.width, lessThan(160));

    final start = tester.getCenter(find.text('narrow-card'));
    final gesture = await tester.startGesture(start);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pump();
    await gesture.moveBy(const Offset(8, 0));
    await tester.pump();

    final feedback = tester.getSize(
      find.byKey(const ValueKey('kanban-card-feedback-narrow-card')),
    );
    expect(feedback.width, closeTo(source.width, 1));

    await gesture.up();
    await tester.pumpAndSettle();
  });
}
