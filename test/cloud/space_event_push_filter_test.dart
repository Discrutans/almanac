import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/cloud/space_sync_pending.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AppEvent _event({
  CalendarEntryKind kind = CalendarEntryKind.event,
  CalendarEntrySource? source,
}) {
  return AppEvent(
    id: 'e1',
    dateTimeRange: DateTimeRange(
      start: DateTime(2026, 11, 17, 18),
      end: DateTime(2026, 11, 17, 19),
    ),
    title: 'школа',
    startTime: '18:00',
    endTime: '19:00',
    color: Colors.blue,
    kind: kind,
    explicitEntrySource: source,
  );
}

void main() {
  test('personal profile never pushes events', () {
    expect(
      shouldPushSpaceEvent(
        profileKind: ProfileKind.personal,
        event: _event(),
      ),
      isFalse,
    );
  });

  test('family space pushes personal events and skips schedules and savings', () {
    expect(
      shouldPushSpaceEvent(
        profileKind: ProfileKind.collaborative,
        event: _event(),
      ),
      isTrue,
    );
    expect(
      shouldPushSpaceEvent(
        profileKind: ProfileKind.collaborative,
        event: _event(kind: CalendarEntryKind.savingsGoal),
      ),
      isFalse,
    );
    expect(
      shouldPushSpaceEvent(
        profileKind: ProfileKind.collaborative,
        event: _event(source: CalendarEntrySource.scheduleGenerated),
      ),
      isFalse,
    );
    expect(
      shouldPushSpaceEvent(
        profileKind: ProfileKind.collaborative,
        event: _event(source: CalendarEntrySource.guestCalendar),
      ),
      isFalse,
    );
  });
}
