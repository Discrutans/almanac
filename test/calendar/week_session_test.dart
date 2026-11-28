import 'package:almanac/calendar/widgets/week/week_grid_slot.dart';
import 'package:almanac/calendar/widgets/week/week_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WeekSession session({
    DateTime? selected,
    int visibleDays = 3,
    double columnWidth = 120,
  }) {
    final next = WeekSession(
      selectedDate: selected ?? DateTime(2026, 6, 17),
      visibleDays: visibleDays,
    );
    next.onLayout(columnWidth: columnWidth, visibleDays: visibleDays);
    return next;
  }

  WeekGridSlot slotOn(DateTime date) => WeekGridSlot(
    date: date,
    startMinutes: 9 * 60,
    endMinutes: 10 * 60,
  );

  test('mount starts with a selected-date reveal', () {
    expect(session().reveal, WeekRevealTarget.selected);
    expect(session().revealDate(), DateTime(2026, 6, 17));
  });

  test('visible selected date does not move the camera', () {
    final s = session();
    s.onSelectedDateChanged(
      date: DateTime(2026, 6, 18),
      visible: true,
      leftAligned: false,
    );
    expect(s.selectedDate, DateTime(2026, 6, 18));
    expect(s.reveal, WeekRevealTarget.none);
    expect(s.highlight, isTrue);
  });

  test('date outside the frame asks the camera to reveal', () {
    final s = session();
    s.consumeReveal();
    s.onSelectedDateChanged(
      date: DateTime(2026, 7, 1),
      visible: false,
      leftAligned: false,
    );
    expect(s.reveal, WeekRevealTarget.selected);
    expect(s.revealDate(), DateTime(2026, 7, 1));
  });

  test('slot blocks selected reveal and never drives the camera', () {
    final s = session();
    s.onSlotChanged(slotOn(DateTime(2026, 6, 18)));
    expect(s.reveal, WeekRevealTarget.none);
    expect(s.canApplyReveal, isFalse);

    s.onSelectedDateChanged(
      date: DateTime(2026, 7, 1),
      visible: false,
      leftAligned: false,
    );
    expect(s.reveal, WeekRevealTarget.none);
    expect(s.canApplyReveal, isFalse);
  });

  test('today overrides an open slot', () {
    final s = session();
    s.onSlotChanged(slotOn(DateTime(2026, 6, 18)));
    s.onTodayPressed();
    expect(s.reveal, WeekRevealTarget.today);
    expect(s.canApplyReveal, isTrue);
    expect(s.revealDate(today: DateTime(2026, 10, 26)), DateTime(2026, 10, 26));
  });

  test('move lock blocks every reveal', () {
    final s = session();
    s.moving = true;
    s.onTodayPressed();
    expect(s.canApplyReveal, isFalse);
    s.onSelectedDateChanged(
      date: DateTime(2026, 7, 1),
      visible: false,
      leftAligned: false,
    );
    expect(s.canApplyReveal, isFalse);
  });

  test('3↔7 keeps the left day and does not chase selectedDate', () {
    final s = session(visibleDays: 7, columnWidth: 360 / 7);
    s.onVisibleDaysChanging(leftIndex: 14);
    expect(s.pendingLeftIndex, 14);
    expect(s.reveal, WeekRevealTarget.none);
  });

  test('swipe clears highlight and pending reveal, not selection', () {
    final s = session();
    s.onUserSwipeStart();
    expect(s.highlight, isFalse);
    expect(s.reveal, WeekRevealTarget.none);
    expect(s.selectedDate, DateTime(2026, 6, 17));
  });

  test('slot stays while its day is in frame, drops when it leaves', () {
    final s = session();
    final date = DateTime(2026, 6, 17);
    s.onSlotChanged(slotOn(date));
    final index = s.dayIndexOf(date);
    final inFrame = s.camera.offsetForLeftIndex(index);
    expect(
      s.slotAfterCamera(offset: inFrame, viewportWidth: 360),
      isNotNull,
    );

    final offFrame = s.camera.offsetForLeftIndex(index + 3);
    expect(s.slotAfterCamera(offset: offFrame, viewportWidth: 360), isNull);
    expect(s.slot, isNull);
  });

  test('slot on a visible day does not ask the camera to move', () {
    final s = session();
    s.consumeReveal();
    final date = DateTime(2026, 6, 18);
    s.onSlotChanged(slotOn(date));
    expect(s.reveal, WeekRevealTarget.none);
    expect(s.canApplyReveal, isFalse);
    expect(s.selectedDate, DateTime(2026, 6, 17));
  });

  test('7-day and 3-day reveal left-align the day', () {
    final seven = session(visibleDays: 7, columnWidth: 100);
    final wednesday = DateTime(2026, 6, 17);
    expect(
      seven.camera.offsetToRevealDayIndex(seven.dayIndexOf(wednesday)),
      seven.dayIndexOf(wednesday) * 100,
    );

    final three = session(visibleDays: 3, columnWidth: 120);
    expect(
      three.camera.offsetToRevealDayIndex(three.dayIndexOf(wednesday)),
      three.dayIndexOf(wednesday) * 120,
    );
  });

  test('period step queues the next left index without a reveal', () {
    final s = session(visibleDays: 7, columnWidth: 100);
    s.consumeReveal();
    s.onPeriodStep(date: DateTime(2026, 6, 18), leftIndex: 5);
    expect(s.selectedDate, DateTime(2026, 6, 18));
    expect(s.pendingLeftIndex, 5);
    expect(s.reveal, WeekRevealTarget.none);
    expect(s.highlight, isTrue);
  });
}
