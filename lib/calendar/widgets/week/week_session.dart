import '../../calendar_event_index.dart';
import 'week_camera.dart';
import 'week_carousel_snap_physics.dart';
import 'week_grid_slot.dart';

/// Sequential week-view pipeline. Later layers never drive earlier ones.
///
/// 1. **Camera** — window + offset (`leftIndex × columnWidth`).
/// 2. **Selection** — highlighted day; may ask the camera to reveal a date.
/// 3. **Slot** — create bar; never moves the camera; dropped off-frame.
/// 4. **Lock** — hold-move / resize freeze the camera; swipe never selects.
enum WeekRevealTarget { none, selected, today }

class WeekSession {
  WeekSession({
    required DateTime selectedDate,
    int visibleDays = 7,
  }) : selectedDate = calendarDayKey(selectedDate),
       visibleDays = visibleDays == 3 ? 3 : 7,
       windowStart = weekCarouselWindowStartFor(selectedDate);

  DateTime selectedDate;
  DateTime windowStart;
  int weeksBehind = weekCarouselWindowWeeksBehind;
  int weeksAhead = weekCarouselWindowWeeksAhead;
  double columnWidth = 0;
  int visibleDays;
  WeekGridSlot? slot;
  bool highlight = true;
  bool moving = false;
  WeekRevealTarget reveal = WeekRevealTarget.selected;
  int? pendingLeftIndex;

  WeekCamera get camera => WeekCamera(
    windowStart: windowStart,
    weeksBehind: weeksBehind,
    weeksAhead: weeksAhead,
    columnWidth: columnWidth,
    visibleDays: visibleDays,
  );

  bool get cameraLocked => moving;

  List<DateTime> get dates => camera.dates;

  int dayIndexOf(DateTime date) {
    final index = dates.indexWhere((day) => isSameCalendarDay(day, date));
    return index < 0 ? 0 : index;
  }

  void applyWindow(WeekCamera next) {
    windowStart = next.windowStart;
    weeksBehind = next.weeksBehind;
    weeksAhead = next.weeksAhead;
    columnWidth = next.columnWidth;
    visibleDays = next.visibleDays;
  }

  /// Layer 1: geometry from [LayoutBuilder]. Does not touch reveal / slot.
  void onLayout({required double columnWidth, required int visibleDays}) {
    this.columnWidth = columnWidth;
    this.visibleDays = visibleDays == 3 ? 3 : 7;
  }

  /// 3 ↔ 7: keep the left visible day; do not chase [selectedDate].
  void onVisibleDaysChanging({required int leftIndex}) {
    pendingLeftIndex = leftIndex;
    reveal = WeekRevealTarget.none;
  }

  /// Layer 2: parent changed [selectedDate].
  ///
  /// Camera moves only when the day is outside the frame and layers 3–4
  /// are not holding it.
  void onSelectedDateChanged({
    required DateTime date,
    required bool visible,
    required bool leftAligned,
  }) {
    selectedDate = calendarDayKey(date);
    highlight = true;
    if (moving || slot != null || visible || leftAligned) {
      reveal = WeekRevealTarget.none;
      return;
    }
    reveal = WeekRevealTarget.selected;
  }

  /// Header arrows: shift the left column by one day without a reveal chase.
  void onPeriodStep({required DateTime date, required int leftIndex}) {
    selectedDate = calendarDayKey(date);
    highlight = true;
    if (moving) {
      reveal = WeekRevealTarget.none;
      return;
    }
    pendingLeftIndex = leftIndex;
    reveal = WeekRevealTarget.none;
  }

  void onMonthChangedWhileSameDate({required bool selectedVisible}) {
    if (!selectedVisible) {
      reveal = WeekRevealTarget.selected;
    }
  }

  /// Today button: explicit camera command, even if a slot is open.
  void onTodayPressed() {
    highlight = true;
    reveal = WeekRevealTarget.today;
  }

  /// Layer 3: slot never drives the camera.
  void onSlotChanged(WeekGridSlot? next) {
    slot = next;
    if (next != null) {
      reveal = WeekRevealTarget.none;
    }
  }

  /// Drop the slot when its day has left the camera.
  WeekGridSlot? slotAfterCamera({
    required double offset,
    required double viewportWidth,
  }) {
    final current = slot;
    if (current == null) return null;
    if (camera.isDateVisible(
      date: current.date,
      offset: offset,
      viewportWidth: viewportWidth,
    )) {
      return current;
    }
    slot = null;
    return null;
  }

  /// Layer 4: swipe owns the camera; selection stays put.
  void onUserSwipeStart() {
    highlight = false;
    reveal = WeekRevealTarget.none;
  }

  DateTime? revealDate({DateTime? today}) {
    switch (reveal) {
      case WeekRevealTarget.none:
        return null;
      case WeekRevealTarget.selected:
        return selectedDate;
      case WeekRevealTarget.today:
        return today ?? calendarDayKey(DateTime.now());
    }
  }

  /// Selected-date reveal yields to slot / move; Today never does.
  bool get canApplyReveal {
    if (reveal == WeekRevealTarget.none) return false;
    if (reveal == WeekRevealTarget.today) return !moving;
    return !moving && slot == null;
  }

  void consumeReveal() {
    reveal = WeekRevealTarget.none;
  }

  void consumePendingLeftIndex() {
    pendingLeftIndex = null;
  }
}
