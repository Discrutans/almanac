import 'package:almanac/calendar/widgets/week/week_camera.dart';
import 'package:almanac/calendar/widgets/week/week_carousel_snap_physics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final windowStart = DateTime(2026, 4, 20); // Monday

  WeekCamera camera({
    double columnWidth = 120,
    int visibleDays = 3,
    DateTime? start,
    int? weeksBehind,
    int? weeksAhead,
  }) {
    return WeekCamera(
      windowStart: start ?? windowStart,
      weeksBehind: weeksBehind ?? weekCarouselWindowWeeksBehind,
      weeksAhead: weeksAhead ?? weekCarouselWindowWeeksAhead,
      columnWidth: columnWidth,
      visibleDays: visibleDays,
    );
  }

  test('offset is always leftIndex × columnWidth', () {
    expect(camera().offsetForLeftIndex(0), 0);
    expect(camera().offsetForLeftIndex(4), 480);
    expect(camera(columnWidth: 360 / 7, visibleDays: 7).offsetForLeftIndex(7), 360);
  });

  test('3-day reveal left-aligns the day', () {
    expect(camera(visibleDays: 3).offsetToRevealDayIndex(10), 1200);
    expect(camera(visibleDays: 3).offsetToRevealDayIndex(8), 960);
  });

  test('7-day reveal left-aligns the day', () {
    expect(camera(columnWidth: 100, visibleDays: 7).offsetToRevealDayIndex(10), 1000);
    expect(camera(columnWidth: 100, visibleDays: 7).offsetToRevealDayIndex(7), 700);
    expect(camera(columnWidth: 100, visibleDays: 7).offsetToRevealDayIndex(0), 0);
  });

  test('remap 7→3 keeps the left day index', () {
    final seven = camera(columnWidth: 360 / 7, visibleDays: 7);
    const left = 14;
    final remapped = seven.remappedOffset(
      currentOffset: seven.offsetForLeftIndex(left),
      newColumnWidth: 120,
      newVisibleDays: 3,
    );
    expect(remapped, 14 * 120);
    expect(
      camera(columnWidth: 120, visibleDays: 3).leftIndexForOffset(remapped),
      left,
    );
  });

  test('remap 3→7 keeps the left day index', () {
    final three = camera(columnWidth: 120, visibleDays: 3);
    const left = 9;
    final remapped = three.remappedOffset(
      currentOffset: three.offsetForLeftIndex(left),
      newColumnWidth: 360 / 7,
      newVisibleDays: 7,
    );
    expect(remapped, closeTo(9 * (360 / 7), 0.001));
  });

  test('leftIndexForOffset follows the left visible day', () {
    expect(
      camera().leftIndexForOffset(240),
      2,
    );
    expect(
      camera(visibleDays: 7).leftIndexForOffset(0),
      0,
    );
  });

  test('isDateVisible uses the same column geometry as offset', () {
    final c = camera(visibleDays: 3);
    final dates = c.dates;
    final selected = DateTime(2026, 6, 17);
    final index = dates.indexWhere(
      (date) =>
          date.year == selected.year &&
          date.month == selected.month &&
          date.day == selected.day,
    );
    final offset = c.offsetForLeftIndex(index);
    expect(
      c.isDateVisible(date: selected, offset: offset, viewportWidth: 360),
      isTrue,
    );
    expect(
      c.isDateVisible(
        date: selected,
        offset: c.offsetForLeftIndex(index + 3),
        viewportWidth: 360,
      ),
      isFalse,
    );
  });

  test('shiftToContain is a no-op while the date is in the window', () {
    expect(camera().shiftToContain(DateTime(2026, 6, 17)), isNull);
  });

  test('shiftToContain rebuilds around a far date', () {
    final shift = camera().shiftToContain(DateTime(2027, 1, 4));
    expect(shift, isNotNull);
    expect(shift!.deltaDays, isNot(0));
    expect(shift.correctBy, -shift.deltaDays * 120);
    expect(
      shift.camera.dates.any(
        (date) => date.year == 2027 && date.month == 1 && date.day == 4,
      ),
      isTrue,
    );
  });

  test('extend behind prepends a week and reports correctBy', () {
    final extended = camera().extend(next: false);
    expect(extended.prependDays, 7);
    expect(extended.correctBy, 7 * 120);
    expect(extended.camera.weeksBehind, weekCarouselWindowWeeksBehind + 1);
    expect(
      extended.camera.windowStart,
      windowStart.subtract(const Duration(days: 7)),
    );
  });

  test('7-day and 3-day snap by one column', () {
    final seven = camera(columnWidth: 100, visibleDays: 7);
    expect(seven.snapColumns, 1);
    expect(
      seven.snapOffset(offset: 140, minExtent: 0, maxExtent: 14000),
      100,
    );
    expect(
      seven.snapOffset(offset: 40, minExtent: 0, maxExtent: 14000),
      0,
    );
    expect(
      seven.snapOffset(
        offset: 160,
        minExtent: 0,
        maxExtent: 14000,
        velocity: 80,
      ),
      200,
    );

    final three = camera(columnWidth: 120, visibleDays: 3);
    expect(three.snapColumns, 1);
    expect(
      three.snapOffset(offset: 160, minExtent: 0, maxExtent: 14000),
      120,
    );
  });

  test('extend ahead only grows weeksAhead', () {
    final extended = camera().extend(next: true);
    expect(extended.prependDays, 0);
    expect(extended.correctBy, 0);
    expect(extended.camera.weeksAhead, weekCarouselWindowWeeksAhead + 1);
    expect(extended.camera.windowStart, windowStart);
  });
}
