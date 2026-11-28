import 'package:almanac/calendar/views/week_view.dart';
import 'package:almanac/calendar/widgets/chrome/calendar_day_badge.dart';
import 'package:almanac/calendar/widgets/chrome/date_cell.dart';
import 'package:almanac/calendar/widgets/week/week_carousel_snap_physics.dart';
import 'package:almanac/calendar/widgets/week/week_carousel_unified.dart';
import 'package:almanac/calendar/widgets/week/week_day_column.dart';
import 'package:almanac/calendar/widgets/week/week_hour_axis.dart';
import 'package:almanac/calendar/widgets/week/week_drag_policy.dart';
import 'package:almanac/calendar/widgets/week/week_grid_slot.dart';
import 'package:almanac/calendar/widgets/week/week_move_scope.dart';
import 'package:almanac/calendar/widgets/week/week_selection_frame.dart';
import 'package:almanac/core/localization/app_localizations.dart';
import 'package:almanac/core/theme/almanac_theme.dart';
import 'package:almanac/state/calendar_toolbar_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime? _weekViewportStart(WidgetTester tester) {
  final context = tester.element(find.byType(WeekCalendarView));
  return ProviderScope.containerOf(
    context,
  ).read(calendarToolbarViewStateProvider)?.weekViewportStart;
}

double _col(double viewportWidth, int visibleDays) {
  return DateCellLayout.weekCarouselColumnWidth(
    viewportWidth,
    visibleDays: visibleDays,
    hourGutter: kWeekCarouselHourLabelWidth,
  );
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

double _carouselOffset(WidgetTester tester) {
  final horizontals = tester
      .widgetList<ListView>(find.byType(ListView))
      .where((view) => view.scrollDirection == Axis.horizontal)
      .where((view) => view.controller != null && view.controller!.hasClients)
      .toList();
  expect(horizontals, isNotEmpty);
  final offsets = [for (final view in horizontals) view.controller!.offset];
  // Sticky strip and timed days share one horizontal offset.
  for (final offset in offsets.skip(1)) {
    expect(offset, closeTo(offsets.first, 1));
  }
  return offsets.first;
}

void main() {
  testWidgets(
    'week carousel centers selected date on mount when scrollToTodayNonce > 0',
    (tester) async {
      const viewportWidth = 360.0;
      const visibleDays = 3;
      final columnWidth = _col(viewportWidth, visibleDays);
      final selectedDate = DateTime(2026, 6, 17);
      final focusedMonth = DateTime(2026, 6, 1);
      final displayDates = weekCarouselWindowDates(
        windowStart: weekCarouselWindowStartFor(selectedDate),
      );
      final selectedIndex = displayDates.indexWhere(
        (date) =>
            date.year == selectedDate.year &&
            date.month == selectedDate.month &&
            date.day == selectedDate.day,
      );

      expect(selectedIndex, greaterThan(0));

      await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: WeekCalendarView(
                  focusedMonth: focusedMonth,
                  selectedDate: selectedDate,
                  weekVisibleDays: visibleDays,
                  scrollToTodayNonce: 3,
                  events: const [],
                  activeProfileId: 'default',
                  onDateSelected: (_) {},
                  onEditEvent: (_) {},
                  onDeleteEvent: (_) async => true,
                  onEventUpdated: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WeekCarouselUnified), findsOneWidget);

      final offset = _carouselOffset(tester);
      expect(offset, closeTo(selectedIndex * columnWidth, 1));
    },
  );

  testWidgets('tapping a neighboring day highlights it without scrolling', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 3;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    final displayDates = weekCarouselWindowDates(
      windowStart: weekCarouselWindowStartFor(selectedDate),
    );

    int indexOf(DateTime date) => displayDates.indexWhere(
      (day) =>
          day.year == date.year &&
          day.month == date.month &&
          day.day == date.day,
    );

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final startDate = DateTime(2026, 6, 17);
    final neighbor = DateTime(2026, 6, 18);
    final startOffset = indexOf(startDate) * columnWidth;
    expect(_carouselOffset(tester), closeTo(startOffset, 1));

    await tester.tap(
      find.byKey(ValueKey('carousel-strip-${neighbor.toIso8601String()}')),
    );
    await tester.pumpAndSettle();

    expect(selectedDate, neighbor);
    expect(_carouselOffset(tester), closeTo(startOffset, 1));
    expect(
      _carouselOffset(tester),
      isNot(closeTo(indexOf(neighbor) * columnWidth, 1)),
    );
  });

  testWidgets(
    'tapping an empty cell on a visible day does not scroll that day to the left',
    (tester) async {
      const viewportWidth = 360.0;
      const visibleDays = 3;
      final columnWidth = _col(viewportWidth, visibleDays);
      final focusedMonth = DateTime(2026, 6, 1);
      var selectedDate = DateTime(2026, 6, 17);
      var dateSelectedCount = 0;
      var weekDateChangedCount = 0;
      final displayDates = weekCarouselWindowDates(
        windowStart: weekCarouselWindowStartFor(selectedDate),
      );

      int indexOf(DateTime date) => displayDates.indexWhere(
        (day) =>
            day.year == date.year &&
            day.month == date.month &&
            day.day == date.day,
      );

      await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return WeekCalendarView(
                      focusedMonth: focusedMonth,
                      selectedDate: selectedDate,
                      weekVisibleDays: visibleDays,
                      events: const [],
                      activeProfileId: 'default',
                      onDateSelected: (date) {
                        dateSelectedCount++;
                        setState(() => selectedDate = date);
                      },
                      onSelectedDateInWeekChanged: (date) {
                        weekDateChangedCount++;
                        setState(() => selectedDate = date);
                      },
                      onEditEvent: (_) {},
                      onDeleteEvent: (_) async => true,
                      onEventUpdated: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final startDate = DateTime(2026, 6, 17);
      final neighbor = DateTime(2026, 6, 18);
      final startOffset = indexOf(startDate) * columnWidth;
      expect(_carouselOffset(tester), closeTo(startOffset, 1));

      final unified = tester.getRect(find.byType(WeekCarouselUnified));
      final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
        viewportWidth,
      );
      await tester.tapAt(
        Offset(
          unified.left + kWeekCarouselHourLabelWidth + columnWidth + columnWidth / 2,
          unified.top + stripHeight + 48,
        ),
      );
      await tester.pumpAndSettle();

      expect(selectedDate, neighbor);
      expect(weekDateChangedCount, 1);
      expect(dateSelectedCount, 0);
      expect(
        tester
            .widget<CalendarDayBadge>(
              find.byKey(
                ValueKey('carousel-strip-${startDate.toIso8601String()}'),
              ),
            )
            .selected,
        isFalse,
      );
      expect(
        tester
            .widget<CalendarDayBadge>(
              find.byKey(
                ValueKey('carousel-strip-${neighbor.toIso8601String()}'),
              ),
            )
            .selected,
        isTrue,
      );
      expect(find.byKey(WeekSelectionFrame.frameKey), findsOneWidget);
      expect(_carouselOffset(tester), closeTo(startOffset, 1));
      expect(
        _carouselOffset(tester),
        isNot(closeTo(indexOf(neighbor) * columnWidth, 1)),
      );
    },
  );

  testWidgets('dragging a slot handle resizes without clearing the slot', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 3;
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    WeekGridSlot? slot;

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    selectedSlot: slot,
                    onSelectedSlotChanged: (next) {
                      setState(() => slot = next);
                    },
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final offsetBefore = _carouselOffset(tester);
    final unified = tester.getRect(find.byType(WeekCarouselUnified));
    final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
      viewportWidth,
    );
    final columnWidth = _col(viewportWidth, visibleDays);
    await tester.tapAt(
      Offset(
        unified.left + kWeekCarouselHourLabelWidth + columnWidth / 2,
        unified.top + stripHeight + 48,
      ),
    );
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(find.byKey(WeekSelectionFrame.endHandleKey), findsOneWidget);
    final startMinutes = slot!.startMinutes;
    final endMinutes = slot!.endMinutes;

    await tester.drag(
      find.byKey(WeekSelectionFrame.endHandleKey),
      Offset(0, stripHeight / 4 + 2),
    );
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(find.byKey(WeekSelectionFrame.frameKey), findsOneWidget);
    expect(slot!.startMinutes, startMinutes);
    expect(slot!.endMinutes, greaterThan(endMinutes));
    expect(_carouselOffset(tester), closeTo(offsetBefore, 1));
  });

  testWidgets(
    'tapping an empty cell in 7-day week does not scroll that day to the left',
    (tester) async {
      const viewportWidth = 360.0;
      const visibleDays = 7;
      final columnWidth = _col(viewportWidth, visibleDays);
      final focusedMonth = DateTime(2026, 6, 1);
      var selectedDate = DateTime(2026, 6, 17);
      final displayDates = weekCarouselWindowDates(
        windowStart: weekCarouselWindowStartFor(selectedDate),
      );

      int indexOf(DateTime date) => displayDates.indexWhere(
        (day) =>
            day.year == date.year &&
            day.month == date.month &&
            day.day == date.day,
      );

      await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return WeekCalendarView(
                      focusedMonth: focusedMonth,
                      selectedDate: selectedDate,
                      weekVisibleDays: visibleDays,
                      events: const [],
                      activeProfileId: 'default',
                      onDateSelected: (date) {
                        setState(() => selectedDate = date);
                      },
                      onSelectedDateInWeekChanged: (date) {
                        setState(() => selectedDate = date);
                      },
                      onEditEvent: (_) {},
                      onDeleteEvent: (_) async => true,
                      onEventUpdated: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final monday = DateTime(2026, 6, 17);
      final neighbor = DateTime(2026, 6, 18);
      final startOffset = indexOf(monday) * columnWidth;
      expect(_carouselOffset(tester), closeTo(startOffset, 1));

      final unified = tester.getRect(find.byType(WeekCarouselUnified));
      final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
        viewportWidth,
      );
      await tester.tapAt(
        Offset(
          unified.left +
              kWeekCarouselHourLabelWidth +
              3 * columnWidth +
              columnWidth / 2,
          unified.top + stripHeight + 48,
        ),
      );
      await tester.pumpAndSettle();

      expect(selectedDate, DateTime(2026, 6, 20));
      expect(find.byKey(WeekSelectionFrame.frameKey), findsOneWidget);
      expect(_carouselOffset(tester), closeTo(startOffset, 1));
      expect(
        _carouselOffset(tester),
        isNot(closeTo(indexOf(neighbor) * columnWidth, 1)),
      );
    },
  );

  testWidgets('tapping a slot on the next 7-day week does not jump back', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 7;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    WeekGridSlot? slot;
    final displayDates = weekCarouselWindowDates(
      windowStart: weekCarouselWindowStartFor(selectedDate),
    );

    int indexOf(DateTime date) => displayDates.indexWhere(
      (day) =>
          day.year == date.year &&
          day.month == date.month &&
          day.day == date.day,
    );

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    selectedSlot: slot,
                    onSelectedSlotChanged: (next) {
                      setState(() => slot = next);
                    },
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final monday = DateTime(2026, 6, 17);
    final nextMonday = DateTime(2026, 6, 24);
    final originOffset = indexOf(monday) * columnWidth;
    expect(_carouselOffset(tester), closeTo(originOffset, 1));

    await tester.drag(
      find.byType(WeekCarouselUnified),
      Offset(-7 * columnWidth, 0),
    );
    await tester.pumpAndSettle();

    final nextOffset = indexOf(nextMonday) * columnWidth;
    expect(_carouselOffset(tester), closeTo(nextOffset, 1));

    final unified = tester.getRect(find.byType(WeekCarouselUnified));
    final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
      viewportWidth,
    );
    await tester.tapAt(
      Offset(
        unified.left + kWeekCarouselHourLabelWidth + columnWidth / 2,
        unified.top + stripHeight + 48,
      ),
    );
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(_sameDay(slot!.date, nextMonday), isTrue);
    expect(selectedDate, nextMonday);
    expect(_carouselOffset(tester), closeTo(nextOffset, 1));
    expect(_carouselOffset(tester), isNot(closeTo(originOffset, 1)));
    expect(_sameDay(_weekViewportStart(tester)!, nextMonday), isTrue);

    final lanes = weekCarouselLanes(
      dates: displayDates,
      selectedDate: selectedDate,
      visibleDays: visibleDays,
      viewportStartIndex: indexOf(nextMonday),
    );
    expect(lanes.every((lane) => !lane.ghost), isTrue);
  });

  testWidgets(
    'tapping another empty cell retargets the slot without scrolling',
    (tester) async {
      const viewportWidth = 360.0;
      const visibleDays = 3;
      final focusedMonth = DateTime(2026, 6, 1);
      var selectedDate = DateTime(2026, 6, 17);
      WeekGridSlot? slot;

      await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return WeekCalendarView(
                      focusedMonth: focusedMonth,
                      selectedDate: selectedDate,
                      weekVisibleDays: visibleDays,
                      events: const [],
                      activeProfileId: 'default',
                      selectedSlot: slot,
                      onSelectedSlotChanged: (next) {
                        setState(() => slot = next);
                      },
                      onDateSelected: (date) {
                        setState(() => selectedDate = date);
                      },
                      onSelectedDateInWeekChanged: (date) {
                        setState(() => selectedDate = date);
                      },
                      onEditEvent: (_) {},
                      onDeleteEvent: (_) async => true,
                      onEventUpdated: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final offsetBefore = _carouselOffset(tester);
      final unified = tester.getRect(find.byType(WeekCarouselUnified));
      final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
        viewportWidth,
      );
      final columnWidth = _col(viewportWidth, visibleDays);

      await tester.tapAt(
        Offset(
          unified.left + kWeekCarouselHourLabelWidth + columnWidth / 2,
          unified.top + stripHeight + 48,
        ),
      );
      await tester.pumpAndSettle();
      expect(slot, isNotNull);

      await tester.tapAt(
        Offset(
          unified.left + kWeekCarouselHourLabelWidth + columnWidth + columnWidth / 2,
          unified.top + stripHeight + 48 + 96,
        ),
      );
      await tester.pumpAndSettle();

      expect(slot, isNotNull);
      expect(find.byKey(WeekSelectionFrame.frameKey), findsOneWidget);
      expect(slot!.endMinutes - slot!.startMinutes, 60);
      expect(_carouselOffset(tester), closeTo(offsetBefore, 1));
    },
  );

  testWidgets(
    'holding the slot body offers a move candidate without scrolling',
    (tester) async {
      const viewportWidth = 360.0;
      const visibleDays = 3;
      final focusedMonth = DateTime(2026, 6, 1);
      var selectedDate = DateTime(2026, 6, 17);
      WeekGridSlot? slot;

      await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return WeekCalendarView(
                      focusedMonth: focusedMonth,
                      selectedDate: selectedDate,
                      weekVisibleDays: visibleDays,
                      events: const [],
                      activeProfileId: 'default',
                      selectedSlot: slot,
                      onSelectedSlotChanged: (next) {
                        setState(() => slot = next);
                      },
                      onDateSelected: (date) {
                        setState(() => selectedDate = date);
                      },
                      onSelectedDateInWeekChanged: (date) {
                        setState(() => selectedDate = date);
                      },
                      onEditEvent: (_) {},
                      onDeleteEvent: (_) async => true,
                      onEventUpdated: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final offsetBefore = _carouselOffset(tester);
      final unified = tester.getRect(find.byType(WeekCarouselUnified));
      final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
        viewportWidth,
      );
      final columnWidth = _col(viewportWidth, visibleDays);
      await tester.tapAt(
        Offset(
          unified.left + kWeekCarouselHourLabelWidth + columnWidth / 2,
          unified.top + stripHeight + 48,
        ),
      );
      await tester.pumpAndSettle();

      expect(slot, isNotNull);
      expect(find.byKey(WeekSelectionFrame.bodyDragKey), findsOneWidget);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(WeekSelectionFrame.bodyDragKey)),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final move = tester
          .widget<WeekMoveScope>(find.byType(WeekMoveScope))
          .controller;
      expect(move.hasPendingCandidate, isTrue);
      expect(move.pendingDelay, weekDragHoldImmediate);
      expect(find.byKey(WeekSelectionFrame.frameKey), findsOneWidget);
      expect(_carouselOffset(tester), closeTo(offsetBefore, 1));

      await gesture.up();
    },
  );

  testWidgets(
    'scrolling with a slot selected does not jump that day to the right',
    (tester) async {
      const viewportWidth = 360.0;
      const visibleDays = 3;
      final columnWidth = _col(viewportWidth, visibleDays);
      final focusedMonth = DateTime(2026, 6, 1);
      var selectedDate = DateTime(2026, 6, 17);
      WeekGridSlot? slot;

      await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return WeekCalendarView(
                      focusedMonth: focusedMonth,
                      selectedDate: selectedDate,
                      weekVisibleDays: visibleDays,
                      events: const [],
                      activeProfileId: 'default',
                      selectedSlot: slot,
                      onSelectedSlotChanged: (next) {
                        setState(() => slot = next);
                      },
                      onDateSelected: (date) {
                        setState(() => selectedDate = date);
                      },
                      onSelectedDateInWeekChanged: (date) {
                        setState(() => selectedDate = date);
                      },
                      onEditEvent: (_) {},
                      onDeleteEvent: (_) async => true,
                      onEventUpdated: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final offsetBefore = _carouselOffset(tester);
      final unified = tester.getRect(find.byType(WeekCarouselUnified));
      final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
        viewportWidth,
      );
      await tester.tapAt(
        Offset(
          unified.left + kWeekCarouselHourLabelWidth + columnWidth + columnWidth / 2,
          unified.top + stripHeight + 48,
        ),
      );
      await tester.pumpAndSettle();

      expect(slot, isNotNull);
      expect(selectedDate, DateTime(2026, 6, 18));
      expect(_carouselOffset(tester), closeTo(offsetBefore, 1));

      await tester.drag(
        find.byType(WeekCarouselUnified),
        Offset(-columnWidth, 0),
      );
      await tester.pumpAndSettle();

      expect(selectedDate, DateTime(2026, 6, 18));
      expect(slot, isNotNull);
      expect(find.byKey(WeekSelectionFrame.frameKey), findsOneWidget);
      expect(_carouselOffset(tester), closeTo(offsetBefore + columnWidth, 1));
    },
  );

  testWidgets(
    'dragging three visible days advances the week without snap-back',
    (tester) async {
      const viewportWidth = 360.0;
      const visibleDays = 3;
      final columnWidth = _col(viewportWidth, visibleDays);
      final focusedMonth = DateTime(2026, 6, 1);
      var selectedDate = DateTime(2026, 6, 17);
      final displayDates = weekCarouselWindowDates(
        windowStart: weekCarouselWindowStartFor(selectedDate),
      );
      final startIndex = displayDates.indexWhere(
        (day) =>
            day.year == selectedDate.year &&
            day.month == selectedDate.month &&
            day.day == selectedDate.day,
      );

      await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return WeekCalendarView(
                      focusedMonth: focusedMonth,
                      selectedDate: selectedDate,
                      weekVisibleDays: visibleDays,
                      events: const [],
                      activeProfileId: 'default',
                      onDateSelected: (date) {
                        setState(() => selectedDate = date);
                      },
                      onSelectedDateInWeekChanged: (date) {
                        setState(() => selectedDate = date);
                      },
                      onEditEvent: (_) {},
                      onDeleteEvent: (_) async => true,
                      onEventUpdated: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(
        find.byType(WeekCarouselUnified),
        Offset(-columnWidth * visibleDays, 0),
      );
      await tester.pumpAndSettle();

      expect(selectedDate, DateTime(2026, 6, 17));
      expect(
        tester
            .widgetList<CalendarDayBadge>(find.byType(CalendarDayBadge))
            .every((badge) => !badge.selected),
        isTrue,
      );

      expect(
        _carouselOffset(tester),
        closeTo((startIndex + visibleDays) * columnWidth, 1),
      );
    },
  );

  testWidgets('rapid selected-date changes retarget without waiting', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 3;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    final displayDates = weekCarouselWindowDates(
      windowStart: weekCarouselWindowStartFor(DateTime(2026, 6, 17)),
    );

    int indexOf(DateTime date) => displayDates.indexWhere(
      (day) =>
          day.year == date.year &&
          day.month == date.month &&
          day.day == date.day,
    );

    Future<void> pumpAt(DateTime selectedDate) {
      return tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: WeekCalendarView(
                  focusedMonth: focusedMonth,
                  selectedDate: selectedDate,
                  weekVisibleDays: visibleDays,
                  events: const [],
                  activeProfileId: 'default',
                  onDateSelected: (_) {},
                  onEditEvent: (_) {},
                  onDeleteEvent: (_) async => true,
                  onEventUpdated: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
    }

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await pumpAt(DateTime(2026, 6, 17));
    await tester.pumpAndSettle();

    await pumpAt(DateTime(2026, 6, 20));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    await pumpAt(DateTime(2026, 6, 23));
    await tester.pumpAndSettle();

    expect(
      _carouselOffset(tester),
      closeTo(indexOf(DateTime(2026, 6, 23)) * columnWidth, 1),
    );
  });

  testWidgets('fling settles on the next day instead of a 3-day page', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 3;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final startOffset = _carouselOffset(tester);
    await tester.drag(
      find.byType(WeekCarouselUnified),
      Offset(-columnWidth, 0),
    );
    await tester.pumpAndSettle();

    expect(selectedDate, DateTime(2026, 6, 17));
    expect(
      tester
          .widgetList<CalendarDayBadge>(find.byType(CalendarDayBadge))
          .every((badge) => !badge.selected),
      isTrue,
    );
    expect(_carouselOffset(tester), closeTo(startOffset + columnWidth, 1));
    expect(_carouselOffset(tester) % columnWidth, closeTo(0, 1));
  });

  testWidgets('scrolling the week clears the selected day highlight', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 3;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final selectedKey = ValueKey(
      'carousel-strip-${selectedDate.toIso8601String()}',
    );
    expect(
      tester.widget<CalendarDayBadge>(find.byKey(selectedKey)).selected,
      isTrue,
    );

    await tester.drag(
      find.byType(WeekCarouselUnified),
      Offset(-columnWidth, 0),
    );
    await tester.pumpAndSettle();

    final badges = tester.widgetList<CalendarDayBadge>(
      find.byType(CalendarDayBadge),
    );
    expect(badges, isNotEmpty);
    expect(badges.every((badge) => !badge.selected), isTrue);
    expect(
      tester
          .widgetList<WeekDayColumn>(find.byType(WeekDayColumn))
          .every((column) => !column.selected),
      isTrue,
    );
    expect(find.byKey(WeekSelectionFrame.frameKey), findsNothing);
    expect(selectedDate, DateTime(2026, 6, 17));
    expect(_carouselOffset(tester) % columnWidth, closeTo(0, 1));
  });

  testWidgets(
    'swiping to the next week updates the camera header without selecting a day',
    (tester) async {
      const viewportWidth = 360.0;
      const visibleDays = 7;
      final columnWidth = _col(viewportWidth, visibleDays);
      final focusedMonth = DateTime(2026, 6, 1);
      var selectedDate = DateTime(2026, 6, 17);
      WeekGridSlot? slot;
      final displayDates = weekCarouselWindowDates(
        windowStart: weekCarouselWindowStartFor(selectedDate),
      );

      int indexOf(DateTime date) => displayDates.indexWhere(
        (day) =>
            day.year == date.year &&
            day.month == date.month &&
            day.day == date.day,
      );

      await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return WeekCalendarView(
                      focusedMonth: focusedMonth,
                      selectedDate: selectedDate,
                      weekVisibleDays: visibleDays,
                      events: const [],
                      activeProfileId: 'default',
                      selectedSlot: slot,
                      onSelectedSlotChanged: (next) {
                        setState(() => slot = next);
                      },
                      onDateSelected: (date) {
                        setState(() => selectedDate = date);
                      },
                      onSelectedDateInWeekChanged: (date) {
                        setState(() => selectedDate = date);
                      },
                      onEditEvent: (_) {},
                      onDeleteEvent: (_) async => true,
                      onEventUpdated: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final monday = DateTime(2026, 6, 17);
      final nextMonday = DateTime(2026, 6, 24);
      expect(_sameDay(_weekViewportStart(tester)!, monday), isTrue);

      await tester.drag(
        find.byType(WeekCarouselUnified),
        Offset(-7 * columnWidth, 0),
      );
      await tester.pumpAndSettle();

      expect(selectedDate, DateTime(2026, 6, 17));
      expect(slot, isNull);
      expect(_sameDay(_weekViewportStart(tester)!, nextMonday), isTrue);
      expect(
        _carouselOffset(tester),
        closeTo(indexOf(nextMonday) * columnWidth, 1),
      );

      final unified = tester.getRect(find.byType(WeekCarouselUnified));
      final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
        viewportWidth,
      );
      await tester.tapAt(
        Offset(
          unified.left + kWeekCarouselHourLabelWidth + columnWidth / 2,
          unified.top + stripHeight + 48,
        ),
      );
      await tester.pumpAndSettle();

      expect(slot, isNotNull);
      expect(_sameDay(slot!.date, nextMonday), isTrue);
      expect(selectedDate, nextMonday);
      expect(
        _carouselOffset(tester),
        closeTo(indexOf(nextMonday) * columnWidth, 1),
      );
      expect(_sameDay(_weekViewportStart(tester)!, nextMonday), isTrue);
    },
  );

  testWidgets('scrolling past a slot day dismisses the frame', (tester) async {
    const viewportWidth = 360.0;
    const visibleDays = 3;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    WeekGridSlot? slot;

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    selectedSlot: slot,
                    onSelectedSlotChanged: (next) {
                      setState(() => slot = next);
                    },
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final unified = tester.getRect(find.byType(WeekCarouselUnified));
    final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
      viewportWidth,
    );
    await tester.tapAt(
      Offset(
        unified.left + kWeekCarouselHourLabelWidth + columnWidth / 2,
        unified.top + stripHeight + 48,
      ),
    );
    await tester.pumpAndSettle();
    expect(slot, isNotNull);

    await tester.drag(
      find.byType(WeekCarouselUnified),
      Offset(-3 * columnWidth, 0),
    );
    await tester.pumpAndSettle();

    expect(slot, isNull);
    expect(find.byKey(WeekSelectionFrame.frameKey), findsNothing);
  });

  testWidgets('switching 3↔7 days keeps the left camera day', (tester) async {
    const viewportWidth = 360.0;
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    var visibleDays = 7;
    WeekGridSlot? slot;

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Future<void> pumpView() {
      return tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return WeekCalendarView(
                      focusedMonth: focusedMonth,
                      selectedDate: selectedDate,
                      weekVisibleDays: visibleDays,
                      events: const [],
                      activeProfileId: 'default',
                      selectedSlot: slot,
                      onSelectedSlotChanged: (next) {
                        setState(() => slot = next);
                      },
                      onDateSelected: (date) {
                        setState(() => selectedDate = date);
                      },
                      onSelectedDateInWeekChanged: (date) {
                        setState(() => selectedDate = date);
                      },
                      onEditEvent: (_) {},
                      onDeleteEvent: (_) async => true,
                      onEventUpdated: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pumpView();
    await tester.pumpAndSettle();

    final sevenWidth = _col(viewportWidth, 7);
    final leftIndex = (_carouselOffset(tester) / sevenWidth).round();

    final unified = tester.getRect(find.byType(WeekCarouselUnified));
    final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
      viewportWidth,
    );
    await tester.tapAt(
      Offset(
        unified.left + kWeekCarouselHourLabelWidth + sevenWidth / 2,
        unified.top + stripHeight + 48,
      ),
    );
    await tester.pumpAndSettle();
    expect(slot, isNotNull);
    final slotDate = slot!.date;

    visibleDays = 3;
    await pumpView();
    await tester.pumpAndSettle();

    final threeWidth = _col(viewportWidth, 3);
    expect(_carouselOffset(tester), closeTo(leftIndex * threeWidth, 1));
    expect(slot, isNotNull);
    expect(_sameDay(slot!.date, slotDate), isTrue);
    expect(selectedDate, DateTime(2026, 6, 17));
  });

  testWidgets('wide 3-day strip and grid share three day cells', (
    tester,
  ) async {
    const viewportWidth = 800.0;
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    WeekGridSlot? slot;

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: 3,
                    events: const [],
                    activeProfileId: 'default',
                    selectedSlot: slot,
                    onSelectedSlotChanged: (next) {
                      setState(() => slot = next);
                    },
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WeekCarouselUnified), findsNothing);
    expect(find.byType(CalendarDayBadge), findsNWidgets(3));
    expect(find.byType(WeekDayColumn), findsNWidgets(3));

    final badge = tester.getRect(find.byType(CalendarDayBadge).at(1));
    final column = tester.getRect(find.byType(WeekDayColumn).at(1));
    expect(column.left, closeTo(badge.left, 2));
    expect(column.width, closeTo(badge.width, 2));
    final columnLeftBefore = column.left;

    await tester.tapAt(Offset(badge.center.dx, column.center.dy));
    await tester.pumpAndSettle();
    expect(slot, isNotNull);
    expect(_sameDay(slot!.date, DateTime(2026, 6, 18)), isTrue);
    expect(selectedDate, DateTime(2026, 6, 18));
    expect(
      tester.getRect(find.byType(WeekDayColumn).at(1)).left,
      closeTo(columnLeftBefore, 1),
    );
  });

  testWidgets('wide 7-day slot stays under the tapped date header', (
    tester,
  ) async {
    const viewportWidth = 800.0;
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    WeekGridSlot? slot;

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: 7,
                    events: const [],
                    activeProfileId: 'default',
                    selectedSlot: slot,
                    onSelectedSlotChanged: (next) {
                      setState(() => slot = next);
                    },
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WeekCarouselUnified), findsNothing);
    expect(find.byType(CalendarDayBadge), findsNWidgets(7));
    expect(find.byType(WeekDayColumn), findsNWidgets(7));

    final badge = tester.getRect(find.byType(CalendarDayBadge).at(3));
    final column = tester.getRect(find.byType(WeekDayColumn).at(3));
    expect(column.left, closeTo(badge.left, 2));
    expect(column.width, closeTo(badge.width, 2));
    final columnLeftBefore = column.left;

    await tester.tapAt(Offset(badge.center.dx, column.center.dy));
    await tester.pumpAndSettle();
    expect(slot, isNotNull);
    expect(_sameDay(slot!.date, DateTime(2026, 6, 18)), isTrue);
    expect(selectedDate, DateTime(2026, 6, 18));
    expect(find.byKey(WeekSelectionFrame.frameKey), findsOneWidget);
    expect(
      tester.getRect(find.byType(WeekDayColumn).at(3)).left,
      closeTo(columnLeftBefore, 1),
    );
  });

  testWidgets('7-day swipe of a few days snaps one column at a time', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 7;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    final displayDates = weekCarouselWindowDates(
      windowStart: weekCarouselWindowStartFor(selectedDate),
    );
    int indexOf(DateTime date) => displayDates.indexWhere(
      (day) =>
          day.year == date.year &&
          day.month == date.month &&
          day.day == date.day,
    );

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final monday = DateTime(2026, 6, 17);
    final shifted = DateTime(2026, 6, 21);
    expect(_carouselOffset(tester), closeTo(indexOf(monday) * columnWidth, 1));

    await tester.drag(
      find.byType(WeekCarouselUnified),
      Offset(-4 * columnWidth, 0),
    );
    await tester.pumpAndSettle();

    expect(selectedDate, DateTime(2026, 6, 17));
    expect(_carouselOffset(tester), closeTo(indexOf(shifted) * columnWidth, 1));
    expect(_sameDay(_weekViewportStart(tester)!, shifted), isTrue);
  });

  testWidgets('7-day week page with a slot clears it off camera', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 7;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    WeekGridSlot? slot;

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    selectedSlot: slot,
                    onSelectedSlotChanged: (next) {
                      setState(() => slot = next);
                    },
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final unified = tester.getRect(find.byType(WeekCarouselUnified));
    final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
      viewportWidth,
    );
    await tester.tapAt(
      Offset(
        unified.left + kWeekCarouselHourLabelWidth + columnWidth * 2.5,
        unified.top + stripHeight + 48,
      ),
    );
    await tester.pumpAndSettle();
    expect(slot, isNotNull);
    final slotDate = slot!.date;

    await tester.drag(
      find.byType(WeekCarouselUnified),
      Offset(-7 * columnWidth, 0),
    );
    await tester.pumpAndSettle();

    expect(_sameDay(slotDate, DateTime(2026, 6, 19)), isTrue);
    expect(slot, isNull);
    expect(find.byKey(WeekSelectionFrame.frameKey), findsNothing);
    expect(
      _sameDay(_weekViewportStart(tester)!, DateTime(2026, 6, 24)),
      isTrue,
    );
  });

  testWidgets('7-day header arrows shift the camera by one column', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 7;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    var navDirection = 0;
    final displayDates = weekCarouselWindowDates(
      windowStart: weekCarouselWindowStartFor(selectedDate),
    );

    int indexOf(DateTime date) => displayDates.indexWhere(
      (day) =>
          day.year == date.year &&
          day.month == date.month &&
          day.day == date.day,
    );

    Future<void> pumpAt() {
      return tester.pumpWidget(
        ProviderScope(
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
            home: MediaQuery(
              data: const MediaQueryData(size: Size(viewportWidth, 700)),
              child: SizedBox(
                width: viewportWidth,
                height: 700,
                child: WeekCalendarView(
                  focusedMonth: focusedMonth,
                  selectedDate: selectedDate,
                  weekVisibleDays: visibleDays,
                  navDirection: navDirection,
                  events: const [],
                  activeProfileId: 'default',
                  onDateSelected: (_) {},
                  onEditEvent: (_) {},
                  onDeleteEvent: (_) async => true,
                  onEventUpdated: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
    }

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await pumpAt();
    await tester.pumpAndSettle();

    final origin = DateTime(2026, 6, 17);
    final next = DateTime(2026, 6, 18);
    expect(_carouselOffset(tester), closeTo(indexOf(origin) * columnWidth, 1));
    expect(_sameDay(_weekViewportStart(tester)!, origin), isTrue);

    selectedDate = next;
    navDirection = 1;
    await pumpAt();
    await tester.pumpAndSettle();

    expect(_carouselOffset(tester), closeTo(indexOf(next) * columnWidth, 1));
    expect(_sameDay(_weekViewportStart(tester)!, next), isTrue);
  });

  testWidgets('empty tap with onEmptySlotTap reports the 1-hour slot', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 3;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    final selectedDate = DateTime(2026, 6, 17);
    WeekGridSlot? slot;
    DateTime? tappedDate;
    TimeOfDay? tappedTime;

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    selectedSlot: slot,
                    onSelectedSlotChanged: (next) {
                      setState(() => slot = next);
                    },
                    onEmptySlotTap: (date, time) {
                      tappedDate = date;
                      tappedTime = time;
                    },
                    onDateSelected: (_) {},
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final unified = tester.getRect(find.byType(WeekCarouselUnified));
    final stripHeight = CalendarDayBadgeLayout.weekStripHeightFromViewport(
      viewportWidth,
    );
    await tester.tapAt(
      Offset(
        unified.left + kWeekCarouselHourLabelWidth + columnWidth / 2,
        unified.top + stripHeight + 48,
      ),
    );
    await tester.pumpAndSettle();

    expect(slot, isNotNull);
    expect(slot!.endMinutes - slot!.startMinutes, 60);
    expect(_sameDay(tappedDate!, selectedDate), isTrue);
    expect(tappedTime, isNotNull);
    expect(tappedTime!.hour * 60 + tappedTime!.minute, slot!.startMinutes);
  });

  testWidgets('hour gutter does not show the previous day badge', (
    tester,
  ) async {
    const viewportWidth = 360.0;
    const visibleDays = 7;
    final columnWidth = _col(viewportWidth, visibleDays);
    final focusedMonth = DateTime(2026, 6, 1);
    var selectedDate = DateTime(2026, 6, 17);
    final displayDates = weekCarouselWindowDates(
      windowStart: weekCarouselWindowStartFor(selectedDate),
    );

    int indexOf(DateTime date) => displayDates.indexWhere(
      (day) =>
          day.year == date.year &&
          day.month == date.month &&
          day.day == date.day,
    );

    await tester.binding.setSurfaceSize(const Size(viewportWidth, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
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
          home: MediaQuery(
            data: const MediaQueryData(size: Size(viewportWidth, 700)),
            child: SizedBox(
              width: viewportWidth,
              height: 700,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return WeekCalendarView(
                    focusedMonth: focusedMonth,
                    selectedDate: selectedDate,
                    weekVisibleDays: visibleDays,
                    events: const [],
                    activeProfileId: 'default',
                    onDateSelected: (date) {
                      setState(() => selectedDate = date);
                    },
                    onSelectedDateInWeekChanged: (date) {
                      setState(() => selectedDate = date);
                    },
                    onEditEvent: (_) {},
                    onDeleteEvent: (_) async => true,
                    onEventUpdated: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final leftIndex = (_carouselOffset(tester) / columnWidth).round();
    expect(leftIndex, greaterThan(0));
    final previous = displayDates[leftIndex - 1];
    final leftDate = displayDates[leftIndex];

    expect(
      find.byKey(ValueKey('carousel-strip-${previous.toIso8601String()}')),
      findsNothing,
    );
    expect(
      find.byKey(ValueKey('carousel-strip-${leftDate.toIso8601String()}')),
      findsOneWidget,
    );

    final unified = tester.getRect(find.byType(WeekCarouselUnified));
    final leftBadge = tester.getRect(
      find.byKey(ValueKey('carousel-strip-${leftDate.toIso8601String()}')),
    );
    expect(
      leftBadge.left,
      greaterThanOrEqualTo(unified.left + kWeekCarouselHourLabelWidth - 1),
    );
  });
}
