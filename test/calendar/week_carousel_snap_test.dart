import 'dart:math' as math;
import 'package:almanac/calendar/calendar_month_grid.dart';
import 'package:almanac/calendar/widgets/chrome/calendar_day_badge.dart';
import 'package:almanac/calendar/widgets/chrome/date_cell.dart';
import 'package:almanac/calendar/widgets/week/week_carousel_snap_physics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('weekCarouselMonthLanes is a solid day tape', () {
    final week = [
      DateTime(2026, 6, 15),
      DateTime(2026, 6, 16),
      DateTime(2026, 6, 17),
      DateTime(2026, 6, 18),
      DateTime(2026, 6, 19),
      DateTime(2026, 6, 20),
      DateTime(2026, 6, 21),
    ];
    final lanes = weekCarouselMonthLanes(DateTime(2026, 6, 1), week);
    expect(lanes.length, monthGridDates(DateTime(2026, 6, 1)).length);
    expect(lanes.every((lane) => !lane.ghost), isTrue);
    expect(lanes.any((lane) => lane.date == week.first), isTrue);
  });

  test('weekCarouselDayIndexForScrollOffset picks center column', () {
    expect(
      weekCarouselDayIndexForScrollOffset(
        offset: 0,
        columnWidth: 120,
        dayCount: 35,
      ),
      1,
    );
    expect(
      weekCarouselDayIndexForScrollOffset(
        offset: 120,
        columnWidth: 120,
        dayCount: 35,
      ),
      2,
    );
    expect(
      weekCarouselDayIndexForScrollOffset(
        offset: 720,
        columnWidth: 120,
        dayCount: 35,
      ),
      7,
    );
    expect(
      weekCarouselDayIndexForScrollOffset(
        offset: 60,
        columnWidth: 120,
        dayCount: 35,
      ),
      2,
    );
  });

  test('weekCarouselLaneIndexForDate finds lane in month grid', () {
    final grid = monthGridDates(DateTime(2026, 6, 1));
    expect(
      weekCarouselLaneIndexForDate(grid, DateTime(2026, 6, 17)),
      grid.indexWhere((date) => date == DateTime(2026, 6, 17)),
    );
  });

  test('weekCarouselMaxSnapPage accounts for visible columns', () {
    expect(weekCarouselMaxSnapPage(laneCount: 35, visibleColumns: 3), 32);
    expect(weekCarouselMaxSnapPage(laneCount: 35, visibleColumns: 7), 28);
    expect(weekCarouselMaxSnapPage(laneCount: 3, visibleColumns: 3), 0);
  });

  test('weekCarouselScrollOffsetForDayIndex centers day in viewport', () {
    expect(
      weekCarouselScrollOffsetForDayIndex(dayIndex: 0, columnWidth: 120),
      -120,
    );
    expect(
      weekCarouselScrollOffsetForDayIndex(dayIndex: 1, columnWidth: 120),
      0,
    );
    expect(
      weekCarouselScrollOffsetForDayIndex(dayIndex: 6, columnWidth: 120),
      600,
    );
  });

  test('3-day lanes never ghost', () {
    final dates = [
      for (var i = 0; i < 10; i++) DateTime(2026, 6, 15).add(Duration(days: i)),
    ];
    final lanes = weekCarouselLanes(
      dates: dates,
      selectedDate: DateTime(2026, 6, 17),
      visibleDays: 3,
    );
    expect(lanes.every((lane) => !lane.ghost), isTrue);
  });

  test('7-day snap is one column, same as 3-day', () {
    const columnWidth = 100.0;
    expect(
      snapWeekCarouselOffsetForRelease(
        offset: 3 * columnWidth,
        columnWidth: columnWidth,
        minExtent: 0,
        maxExtent: 14000,
        velocity: 0,
        snapColumns: 1,
      ),
      300,
    );
    expect(
      snapWeekCarouselOffsetForRelease(
        offset: 2.4 * columnWidth,
        columnWidth: columnWidth,
        minExtent: 0,
        maxExtent: 14000,
        velocity: 80,
        snapColumns: 1,
      ),
      200,
    );
    expect(
      snapWeekCarouselOffset(
        offset: 160,
        columnWidth: columnWidth,
        minExtent: 0,
        maxExtent: 14000,
        snapColumns: 1,
      ),
      200,
    );
  });

  test('snapWeekCarouselOffsetForRelease steps a column on strong fling', () {
    expect(
      snapWeekCarouselOffsetForRelease(
        offset: 40,
        columnWidth: 120,
        minExtent: 0,
        maxExtent: 960,
        velocity: 0,
      ),
      0,
    );
    expect(
      snapWeekCarouselOffsetForRelease(
        offset: 40,
        columnWidth: 120,
        minExtent: 0,
        maxExtent: 960,
        velocity: weekCarouselStrongFlingVelocity + 1,
      ),
      120,
    );
  });

  test('snapWeekCarouselOffset aligns to column width', () {
    expect(
      snapWeekCarouselOffset(
        offset: 105,
        columnWidth: 120,
        minExtent: 0,
        maxExtent: 960,
      ),
      120,
    );
    expect(
      snapWeekCarouselOffset(
        offset: 55,
        columnWidth: 120,
        minExtent: 0,
        maxExtent: 960,
      ),
      0,
    );
    expect(
      snapWeekCarouselOffset(
        offset: 950,
        columnWidth: 120,
        minExtent: 0,
        maxExtent: 960,
      ),
      960,
    );
  });

  test(
    'weekCarouselWindowDates is a continuous day strip around selection',
    () {
      final selected = DateTime(2026, 6, 17);
      final start = weekCarouselWindowStartFor(selected);
      final dates = weekCarouselWindowDates(windowStart: start);

      expect(
        dates.length,
        7 * (weekCarouselWindowWeeksBehind + 1 + weekCarouselWindowWeeksAhead),
      );
      expect(start, DateTime(2026, 4, 20));
      expect(dates.first, start);
      for (var i = 1; i < dates.length; i++) {
        expect(dates[i].difference(dates[i - 1]).inDays, 1);
      }

      final lanes = weekCarouselLanes(dates: dates, selectedDate: selected);
      expect(lanes.every((lane) => !lane.ghost), isTrue);
      expect(lanes.map((lane) => lane.date), dates);
    },
  );

  test(
    'week date header matches list badge and stays within month cell height',
    () {
      expect(
        CalendarDayBadgeLayout.weekStripHeightFromViewport(360),
        CalendarDayBadgeLayout.defaultSize,
      );
      expect(
        CalendarDayBadgeLayout.weekStripHeightFromViewport(360),
        lessThanOrEqualTo(DateCellLayout.cellSide(360)),
      );
      expect(
        CalendarDayBadgeLayout.weekStripHeightFromViewport(280),
        DateCellLayout.cellSide(280),
      );
      expect(
        CalendarDayBadgeLayout.weekStripHeightFromViewport(1200),
        CalendarDayBadgeLayout.defaultSize,
      );
    },
  );

  test('weekVisibleSpanDates is 7 or 3 consecutive days', () {
    expect(weekVisibleSpanDates(DateTime(2026, 6, 17), 7), [
      DateTime(2026, 6, 15),
      DateTime(2026, 6, 16),
      DateTime(2026, 6, 17),
      DateTime(2026, 6, 18),
      DateTime(2026, 6, 19),
      DateTime(2026, 6, 20),
      DateTime(2026, 6, 21),
    ]);
    expect(weekVisibleSpanDates(DateTime(2026, 6, 17), 3), [
      DateTime(2026, 6, 17),
      DateTime(2026, 6, 18),
      DateTime(2026, 6, 19),
    ]);
  });

  test('weekCarouselColumnWidth fits three days in the viewport', () {
    expect(DateCellLayout.weekCarouselColumnWidth(360), 120);
    expect(
      DateCellLayout.weekCarouselColumnWidth(360, visibleDays: 7),
      360 / 7,
    );
    expect(
      DateCellLayout.weekCarouselVisibleDays *
          DateCellLayout.weekCarouselColumnWidth(360),
      360,
    );
    expect(
      DateCellLayout.weekCarouselColumnWidth(
        360,
        visibleDays: 7,
        hourGutter: 54,
      ),
      (360 - 54) / 7,
    );
  });

  test('centering a day shows yesterday, today and tomorrow', () {
    final today = DateTime(2026, 9, 18);
    expect(weekCarouselVisibleDatesAround(today), [
      DateTime(2026, 9, 17),
      DateTime(2026, 9, 18),
      DateTime(2026, 9, 19),
    ]);
    expect(
      weekCarouselDayIndexForScrollOffset(
        offset: weekCarouselScrollOffsetForDayIndex(
          dayIndex: 10,
          columnWidth: 120,
        ),
        columnWidth: 120,
        dayCount: 21,
      ),
      10,
    );
  });

  test('weekCarouselSnapSpring eases in without a bounce', () {
    final spring = weekCarouselSnapSpring;
    final critical = 2 * math.sqrt(spring.mass * spring.stiffness);
    expect(spring.damping, lessThan(critical));
    expect(spring.damping, greaterThan(critical * 0.75));
  });

  test('weekCarouselViewportStartIndex follows the left visible day', () {
    expect(
      weekCarouselViewportStartIndex(
        offset: 240,
        columnWidth: 120,
        dayCount: 35,
        visibleDays: 3,
      ),
      2,
    );
    expect(
      weekCarouselViewportStartIndex(
        offset: 0,
        columnWidth: 120,
        dayCount: 10,
        visibleDays: 7,
      ),
      0,
    );
    expect(
      weekCarouselViewportStartIndex(
        offset: 900,
        columnWidth: 120,
        dayCount: 10,
        visibleDays: 7,
      ),
      3,
    );
  });

  test('weekCarouselAttractDuration is short enough to retarget quickly', () {
    final onePage = weekCarouselAttractDuration(
      distance: 360,
      columnWidth: 360,
    );
    final twoPages = weekCarouselAttractDuration(
      distance: 720,
      columnWidth: 360,
    );
    expect(onePage.inMilliseconds, greaterThanOrEqualTo(140));
    expect(onePage.inMilliseconds, lessThanOrEqualTo(200));
    expect(twoPages.inMilliseconds, greaterThan(onePage.inMilliseconds));
    expect(twoPages.inMilliseconds, lessThanOrEqualTo(260));
  });
}
