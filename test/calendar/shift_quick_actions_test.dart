import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/shift_quick_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalender/kalender.dart';

AppEvent _shift({int? overtimeMinutes, bool skipped = false}) {
  return AppEvent(
    id: 'schedule-demo-${DateTime(2026, 9, 9).millisecondsSinceEpoch}',
    dateTimeRange: DateTimeRange(
      start: DateTime(2026, 9, 9, 8),
      end: DateTime(2026, 9, 9, 17),
    ),
    title: 'Смена',
    startTime: '08:00',
    endTime: '17:00',
    color: Colors.blue,
    seriesId: 'schedule-demo',
    overtimeMinutes: overtimeMinutes,
    shiftSkipped: skipped,
  );
}

void main() {
  test('setOvertime records hours and minutes and zero clears', () {
    final source = _shift();
    final ninety = applyShiftQuickActionPatch(
      source: source,
      action: ShiftQuickAction.setOvertime,
      overtimeMinutes: 90,
    );
    expect(ninety.overtimeMinutes, 90);

    final replaced = applyShiftQuickActionPatch(
      source: ninety,
      action: ShiftQuickAction.setOvertime,
      overtimeMinutes: 45,
    );
    expect(replaced.overtimeMinutes, 45);

    final cleared = applyShiftQuickActionPatch(
      source: replaced,
      action: ShiftQuickAction.setOvertime,
      overtimeMinutes: 0,
    );
    expect(cleared.overtimeMinutes, isNull);
  });

  test('setOvertime is ignored while the shift is skipped', () {
    final skipped = _shift(skipped: true);
    final updated = applyShiftQuickActionPatch(
      source: skipped,
      action: ShiftQuickAction.setOvertime,
      overtimeMinutes: 60,
    );
    expect(updated.overtimeMinutes, isNull);
    expect(updated.shiftSkipped, isTrue);
  });
}
