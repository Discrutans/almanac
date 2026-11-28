import '../../calendar_event_index.dart';
import 'week_carousel_snap_physics.dart';

/// Horizontal camera for the week-day ribbon: one day index × column width.
///
/// [selectedDate] is not part of the camera — it only highlights a badge.
/// Programmatic reveal (Today / date outside the frame) uses
/// [offsetToRevealDayIndex]; user gestures snap one column at a time.
class WeekCamera {
  const WeekCamera({
    required this.windowStart,
    this.weeksBehind = weekCarouselWindowWeeksBehind,
    this.weeksAhead = weekCarouselWindowWeeksAhead,
    required this.columnWidth,
    required this.visibleDays,
  });

  final DateTime windowStart;
  final int weeksBehind;
  final int weeksAhead;
  final double columnWidth;
  final int visibleDays;

  int get clampedVisibleDays => visibleDays == 3 ? 3 : 7;

  /// Snap unit is always one day column (3- and 7-day).
  int get snapColumns => 1;

  int get dayCount => 7 * (weeksBehind + 1 + weeksAhead);

  int get maxLeftIndex {
    final days = clampedVisibleDays;
    return dayCount > days ? dayCount - days : 0;
  }

  List<DateTime> get dates => weekCarouselWindowDates(
    windowStart: windowStart,
    weeksBehind: weeksBehind,
    weeksAhead: weeksAhead,
  );

  double snapOffset({
    required double offset,
    required double minExtent,
    required double maxExtent,
    double velocity = 0,
  }) {
    return snapWeekCarouselOffsetForRelease(
      offset: offset,
      columnWidth: columnWidth,
      minExtent: minExtent,
      maxExtent: maxExtent,
      velocity: velocity,
      snapColumns: snapColumns,
    );
  }

  /// Pixel offset of the left-most visible day. Single formula for 3 and 7.
  double offsetForLeftIndex(int leftIndex) {
    if (columnWidth <= 0) return 0;
    return leftIndex.clamp(0, maxLeftIndex) * columnWidth;
  }

  int leftIndexForOffset(double offset) {
    return weekCarouselViewportStartIndex(
      offset: offset,
      columnWidth: columnWidth,
      dayCount: dayCount,
      visibleDays: clampedVisibleDays,
    );
  }

  /// Bring [dayIndex] into the frame by left-aligning that day.
  double offsetToRevealDayIndex(int dayIndex) {
    if (columnWidth <= 0 || dayIndex < 0) return 0;
    return offsetForLeftIndex(dayIndex);
  }

  /// Keep the left visible day when column width / visible-days change.
  double remappedOffset({
    required double currentOffset,
    required double newColumnWidth,
    required int newVisibleDays,
  }) {
    final left = leftIndexForOffset(currentOffset);
    return WeekCamera(
      windowStart: windowStart,
      weeksBehind: weeksBehind,
      weeksAhead: weeksAhead,
      columnWidth: newColumnWidth,
      visibleDays: newVisibleDays,
    ).offsetForLeftIndex(left);
  }

  bool isDateVisible({
    required DateTime date,
    required double offset,
    required double viewportWidth,
  }) {
    if (columnWidth <= 0 || viewportWidth <= 0) return false;
    final lane = weekCarouselLaneIndexForDate(dates, date);
    final columnLeft = lane * columnWidth - offset;
    final columnRight = columnLeft + columnWidth;
    return columnRight > 1 && columnLeft < viewportWidth - 1;
  }

  /// Rebuild the window around [selectedDate] when it left the loaded range.
  WeekCameraShift? shiftToContain(DateTime selectedDate) {
    final key = calendarDayKey(selectedDate);
    if (dates.any((date) => isSameCalendarDay(date, key))) return null;
    final newStart = weekCarouselWindowStartFor(key);
    if (isSameCalendarDay(newStart, windowStart)) return null;
    final deltaDays = newStart.difference(windowStart).inDays;
    return WeekCameraShift(
      camera: WeekCamera(
        windowStart: newStart,
        columnWidth: columnWidth,
        visibleDays: visibleDays,
      ),
      deltaDays: deltaDays,
    );
  }

  WeekCameraExtend extend({required bool next}) {
    if (next) {
      return WeekCameraExtend(
        camera: WeekCamera(
          windowStart: windowStart,
          weeksBehind: weeksBehind,
          weeksAhead: weeksAhead + 1,
          columnWidth: columnWidth,
          visibleDays: visibleDays,
        ),
        prependDays: 0,
      );
    }
    return WeekCameraExtend(
      camera: WeekCamera(
        windowStart: calendarDayKey(
          windowStart.subtract(const Duration(days: 7)),
        ),
        weeksBehind: weeksBehind + 1,
        weeksAhead: weeksAhead,
        columnWidth: columnWidth,
        visibleDays: visibleDays,
      ),
      prependDays: 7,
    );
  }
}

class WeekCameraShift {
  const WeekCameraShift({required this.camera, required this.deltaDays});

  final WeekCamera camera;
  final int deltaDays;

  double get correctBy => -deltaDays * camera.columnWidth;
}

class WeekCameraExtend {
  const WeekCameraExtend({required this.camera, required this.prependDays});

  final WeekCamera camera;
  final int prependDays;

  double get correctBy => prependDays * camera.columnWidth;
}
