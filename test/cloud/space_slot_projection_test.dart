import 'package:almanac/booking/booking_slot_calendar_projection.dart';
import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/cloud/space_slot_projection.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/platform/session_types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 11, 26);

  List<AppEvent> cloudSlots() {
    return SpaceSlotProjection.expand(
      spaceId: 'salon-1',
      services: [
        SpaceService(
          id: 'cut',
          title: 'Стрижка',
          durationMinutes: 60,
          cycleStartDate: day,
          workDays: 5,
          restDays: 2,
          slotStarts: const [10 * 60],
        ),
      ],
      windows: const [],
      requests: const [],
      rangeStart: day,
      rangeEnd: DateTime(2026, 11, 27),
      asOwner: false,
    );
  }

  AppEvent sessionSlot() {
    return BookingSlotCalendarProjection.expand(
      sessions: [
        PlatformSession(
          id: 's1',
          token: 'tokentoken12abcd',
          profileId: 'profile-1',
          mode: SessionMode.booking,
          title: 'Стрижка',
          state: SessionState(
            slots: [
              SessionSlot(
                id: 'slot-1',
                start: DateTime(2026, 11, 26, 12),
                end: DateTime(2026, 11, 26, 13),
              ),
            ],
          ),
          version: 1,
          status: SessionStatus.open,
          createdAt: day,
        ),
      ],
      rangeStart: day,
      rangeEnd: DateTime(2026, 11, 27),
      profileId: 'profile-1',
    ).single;
  }

  test('space projection chips are cloud slots', () {
    final slots = cloudSlots();
    expect(slots, hasLength(1));
    expect(slots.single.notes, isNull);
    expect(SpaceSlotProjection.isCloudSlot(slots.single), isTrue);
    expect(
      SpaceSlotProjection.cloudSlotsOnDate(events: slots, day: day),
      hasLength(1),
    );
  });

  test('legacy session chips are not cloud slots even if notes match id', () {
    final session = sessionSlot();
    expect(SpaceSlotProjection.isCloudSlot(session), isFalse);
    final colliding = session.copyWith(notes: 'profile-1');
    expect(colliding.notes, colliding.contextProfileId);
    expect(SpaceSlotProjection.isCloudSlot(colliding), isFalse);
    expect(
      SpaceSlotProjection.cloudSlotsOnDate(
        events: [...cloudSlots(), session, colliding],
        day: day,
      ),
      hasLength(1),
    );
  });

  test('retagged guest offer is still a cloud slot', () {
    final slot = cloudSlots().single;
    final retagged = slot.copyWith(
      explicitEntrySource: CalendarEntrySource.bookingOffer,
    );
    expect(SpaceSlotProjection.isCloudSlot(retagged), isTrue);
    expect(
      SpaceSlotProjection.cloudSlotsOnDate(events: [retagged], day: day),
      hasLength(1),
    );
  });

  test('local booking event occupies the matching free slot', () {
    final slot = cloudSlots().single;
    final booked = AppEvent(
      id: AppEvent.bookingEventId('req-1'),
      dateTimeRange: slot.dateTimeRange,
      title: 'Анна',
      startTime: slot.startTime,
      endTime: slot.endTime,
      color: Colors.blueGrey,
      contextProfileId: 'salon-1',
      explicitEntrySource: CalendarEntrySource.booking,
    );
    final occupancy = SpaceSlotProjection.occupancyOf(
      spaceId: 'salon-1',
      requests: const [],
      localEvents: [booked],
    );
    final remaining = SpaceSlotProjection.expand(
      spaceId: 'salon-1',
      services: [
        SpaceService(
          id: 'cut',
          title: 'Стрижка',
          durationMinutes: 60,
          cycleStartDate: day,
          workDays: 5,
          restDays: 2,
          slotStarts: const [10 * 60],
        ),
      ],
      windows: const [],
      requests: occupancy,
      rangeStart: day,
      rangeEnd: DateTime(2026, 11, 27),
      asOwner: true,
    );
    expect(remaining, isEmpty);
  });

  test('a booking hides only its own service at the same hour', () {
    final cutCycle = SpaceService(
      id: 'cut',
      title: 'Стрижка',
      durationMinutes: 60,
      cycleStartDate: day,
      workDays: 5,
      restDays: 2,
      slotStarts: const [10 * 60],
    );
    final colorCycle = SpaceService(
      id: 'color',
      title: 'Окрашивание',
      durationMinutes: 90,
      cycleStartDate: day,
      workDays: 5,
      restDays: 2,
      slotStarts: const [10 * 60],
    );
    final remaining = SpaceSlotProjection.expand(
      spaceId: 'salon-1',
      services: [cutCycle, colorCycle],
      windows: const [],
      requests: [
        SpaceBookingRequest(
          id: 'r1',
          spaceId: 'salon-1',
          serviceId: 'cut',
          start: DateTime(2026, 11, 26, 10),
          end: DateTime(2026, 11, 26, 11),
          memberId: 'm',
          fields: const {'name': 'Анна'},
          status: SpaceRequestStatus.confirmed,
        ),
      ],
      rangeStart: day,
      rangeEnd: DateTime(2026, 11, 27),
      asOwner: true,
    );
    expect(remaining, hasLength(1));
    expect(remaining.single.title, 'Окрашивание');
  });

  test(
    'serviceForEvent matches the slot service id, not the first service',
    () {
      const cut = SpaceService(
        id: 'cut',
        title: 'Стрижка',
        durationMinutes: 45,
      );
      const color = SpaceService(
        id: 'color',
        title: 'Окрашивание',
        durationMinutes: 90,
      );
      final start = DateTime(2026, 11, 26, 10);
      final event = AppEvent(
        id: AppEvent.bookingSlotEventId(
          'salon-1',
          '${color.id}-${start.toIso8601String()}',
        ),
        dateTimeRange: DateTimeRange(
          start: start,
          end: start.add(const Duration(minutes: 90)),
        ),
        title: color.title,
        startTime: '10:00',
        endTime: '11:30',
        color: Colors.teal,
      );
      expect(
        SpaceSlotProjection.serviceForEvent(event, [cut, color])?.id,
        'color',
      );
      expect(SpaceSlotProjection.byId([cut, color], 'color')?.id, 'color');
    },
  );

  test('serviceForEvent prefers the longest matching service id', () {
    const cut = SpaceService(id: 'cut', title: 'Стрижка', durationMinutes: 45);
    const extra = SpaceService(
      id: 'cut-extra',
      title: 'Стрижка плюс',
      durationMinutes: 90,
    );
    final start = DateTime(2026, 11, 26, 10);
    final event = AppEvent(
      id: AppEvent.bookingSlotEventId(
        'salon-1',
        '${extra.id}-${start.toIso8601String()}',
      ),
      dateTimeRange: DateTimeRange(
        start: start,
        end: start.add(const Duration(minutes: 90)),
      ),
      title: extra.title,
      startTime: '10:00',
      endTime: '11:30',
      color: Colors.teal,
    );
    expect(
      SpaceSlotProjection.serviceForEvent(event, [cut, extra])?.id,
      'cut-extra',
    );
    expect(
      SpaceSlotProjection.serviceForEvent(event, [extra, cut])?.id,
      'cut-extra',
    );
  });
}
