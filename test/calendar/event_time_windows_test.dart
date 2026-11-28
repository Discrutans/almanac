import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/event_time_interval.dart';
import 'package:almanac/calendar/event_time_utils.dart';
import 'package:almanac/calendar/ical_export.dart';
import 'package:almanac/calendar/views/kanban/kanban_board_logic.dart';
import 'package:almanac/calendar/widgets/week/week_hour_layout.dart';
import 'package:almanac/cloud/space_event_codec.dart';
import 'package:almanac/data/local/local_data_codec.dart';
import 'package:almanac/data/profiles/context_profile.dart';
import 'package:almanac/data/schedules/cyclic_schedule_generator.dart';
import 'package:almanac/notifications/event_reminder_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalender/kalender.dart';

AppEvent _sport() {
  final day = DateTime(2026, 11, 24, 10);
  return AppEvent(
    id: 'sport-1',
    dateTimeRange: DateTimeRange(
      start: day,
      end: day.add(const Duration(hours: 1)),
    ),
    title: 'Спорт',
    startTime: '10:00',
    endTime: '11:00',
    extraIntervals: const [
      EventTimeInterval(startTime: '19:00', endTime: '20:00'),
    ],
    color: Colors.teal,
    reminderMinutesBefore: 15,
  );
}

void main() {
  test('packWeekTimedEvents emits two placements for one event id', () {
    final packed = packWeekTimedEvents([_sport()]);
    expect(packed, hasLength(2));
    expect(packed.map((item) => item.event.id).toSet(), {'sport-1'});
    expect(packed.map((item) => item.intervalIndex).toList(), [0, 1]);
    expect(packed.first.startMinutes, 10 * 60);
    expect(packed.last.startMinutes, 19 * 60);
  });

  test('formatEventTimeRange joins extra windows', () {
    expect(formatEventTimeRange(_sport()), '10:00–11:00, 19:00–20:00');
  });

  test('kanban shows one card for a split event', () {
    final day = DateTime(2026, 11, 24);
    expect(kanbanEventsOnDate([_sport()], day), hasLength(1));
  });

  test('reminders fire before each window', () {
    final now = DateTime(2026, 11, 24, 8);
    final candidates = collectUpcomingEventReminders(
      events: [_sport()],
      now: now,
    );
    expect(candidates, hasLength(2));
    expect(candidates.first.fireAt, DateTime(2026, 11, 24, 9, 45));
    expect(candidates.last.fireAt, DateTime(2026, 11, 24, 18, 45));
  });

  test('local snapshot roundtrips extraIntervals', () {
    const profile = ContextProfile(id: 'default', name: 'Personal');
    final snapshot = LocalDataSnapshot(
      profiles: const [profile],
      activeProfileId: 'default',
      visibleProfileIds: {'default'},
      eventsByProfile: {
        'default': [_sport()],
      },
      schedulesByProfile: const {},
      templatesByProfile: const {},
      requestsByProfile: const {},
    );
    final restored = LocalDataSnapshot.decode(
      LocalDataSnapshot.encode(snapshot),
    );
    final event = restored.eventsByProfile['default']!.single;
    expect(event.extraIntervals, hasLength(1));
    expect(event.extraIntervals.single.startTime, '19:00');
  });

  test('space codec roundtrips extraIntervals', () {
    final record = spaceEventFromApp(
      event: _sport(),
      spaceId: 'space',
      authorId: 'u1',
    );
    final restored = appEventFromSpace(record);
    expect(restored.extraIntervals.single.endTime, '20:00');
  });

  test('ics exports one VEVENT per window', () {
    final ics = IcsCalendarExport.exportEvents([_sport()]);
    expect('BEGIN:VEVENT'.allMatches(ics), hasLength(2));
    expect(ics, contains('UID:sport-1-1@almanac'));
  });

  test('split schedule expands to one event with two week placements', () {
    final schedule = CyclicWorkSchedule(
      id: 'shift-1',
      profileId: 'default',
      title: 'Смена',
      startTime: '07:00',
      endTime: '08:00',
      extraIntervals: const [
        EventTimeInterval(startTime: '17:00', endTime: '18:00'),
      ],
      colorValue: 0xFF009688,
      kind: CyclicScheduleKind.shiftCycle,
      cycleStartDate: DateTime(2026, 11, 24),
      workDays: 1,
      restDays: 1,
    );
    final events = CyclicScheduleEventGenerator.expandForRange(
      schedules: [schedule],
      rangeStart: DateTime(2026, 11, 24),
      rangeEnd: DateTime(2026, 11, 25),
    );
    expect(events, hasLength(1));
    expect(events.single.extraIntervals, hasLength(1));
    final packed = packWeekTimedEvents(events);
    expect(packed, hasLength(2));
    expect(packed.map((item) => item.event.id).toSet(), hasLength(1));
    expect(eventWorkDurationMinutes(events.single), 120);
  });

  test(
    'resolveParentShiftEvent matches the evening window of a split shift',
    () {
      final day = DateTime(2026, 11, 24);
      final shift = AppEvent(
        id: 'schedule-shift-1-${day.millisecondsSinceEpoch}',
        dateTimeRange: DateTimeRange(
          start: DateTime(day.year, day.month, day.day, 7),
          end: DateTime(day.year, day.month, day.day, 8),
        ),
        title: 'Смена',
        startTime: '07:00',
        endTime: '08:00',
        extraIntervals: const [
          EventTimeInterval(startTime: '17:00', endTime: '18:00'),
        ],
        color: Colors.blue,
        seriesId: 'schedule-shift-1',
        explicitEntrySource: CalendarEntrySource.scheduleGenerated,
      );
      expect(
        resolveParentShiftEvent(
          startMinutes: 17 * 60,
          endMinutes: 18 * 60,
          dayEvents: [shift],
        )?.id,
        shift.id,
      );
    },
  );

  test('multi-day event repeats only the configured windows on each day', () {
    final event = AppEvent(
      id: 'span-windows',
      dateTimeRange: DateTimeRange(
        start: DateTime(2026, 11, 1, 8),
        end: DateTime(2026, 11, 3, 9),
      ),
      title: 'Slots',
      startTime: '08:00',
      endTime: '09:00',
      extraIntervals: const [
        EventTimeInterval(startTime: '12:00', endTime: '13:00'),
        EventTimeInterval(startTime: '18:00', endTime: '19:00'),
      ],
      color: Colors.blue,
    );
    for (final day in [
      DateTime(2026, 11, 1),
      DateTime(2026, 11, 2),
      DateTime(2026, 11, 3),
    ]) {
      final packed = packWeekTimedEvents([event], day: day);
      expect(packed, hasLength(3), reason: '$day');
      expect(
        packed.map((item) => (item.startMinutes, item.endMinutes)).toList(),
        [
          (8 * 60, 9 * 60),
          (12 * 60, 13 * 60),
          (18 * 60, 19 * 60),
        ],
      );
    }
    expect(
      packWeekTimedEvents([event], day: DateTime(2026, 10, 31)),
      isEmpty,
    );
    expect(
      packWeekTimedEvents([event], day: DateTime(2026, 11, 4)),
      isEmpty,
    );
  });

  test('resizing the evening window leaves morning intact', () {
    final updated = resizeTimedEventTimes(
      _sport(),
      startMinutes: 19 * 60 + 15,
      endMinutes: 20 * 60,
      intervalIndex: 1,
    );
    expect(updated.startTime, '10:00');
    expect(updated.endTime, '11:00');
    expect(updated.extraIntervals.single.startTime, '19:15');
  });
}
