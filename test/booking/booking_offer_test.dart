import 'package:almanac/booking/booking_offer.dart';
import 'package:almanac/booking/ydb_offer_booking_service.dart';
import 'package:almanac/calendar/calendar_entry_capabilities.dart';
import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/cloud/space_slot_projection.dart';
import 'package:almanac/platform/session_types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('booking form display name prefers client_name', () {
    expect(
      YdbOfferBookingService.displayName(
        fields: const {'client_name': 'Анна', 'phone': '1'},
        fallback: 'Гость',
      ),
      'Анна',
    );
    expect(
      YdbOfferBookingService.displayName(
        fields: const {'phone': '123'},
        fallback: 'Гость',
      ),
      '123',
    );
  });

  test('booking offer converts to a persisted booking for the guest', () {
    final start = DateTime(2026, 9, 16, 11);
    final offer = BookingOfferEvents.fromSlot(
      slot: SessionSlot(
        id: 'slot-a',
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'Стрижка',
      profileId: 'studio',
    );

    expect(offer.entrySource, CalendarEntrySource.bookingOffer);
    expect(offer.id, AppEvent.bookingOfferEventId('slot-a'));
    expect(offer.isPersistedMaster, isTrue);
    expect(BookingOfferEvents.isOnDate(offer, DateTime(2026, 9, 16)), isTrue);
    expect(BookingOfferEvents.timeLabel(offer), '11:00–12:00');

    final booked = BookingOfferEvents.booked(
      offer: offer,
      guestProfileId: 'anna',
      guestName: 'Анна',
    );
    expect(booked.id, offer.id);
    expect(booked.entrySource, CalendarEntrySource.booking);
    expect(booked.title, 'Стрижка — Анна');
    expect(booked.isPersistedMaster, isTrue);
    expect(BookingOfferEvents.isBookedBy(booked, profileId: 'anna'), isTrue);
    expect(BookingOfferEvents.isBookedBy(booked, profileId: 'other'), isFalse);

    final released = BookingOfferEvents.released(booked);
    expect(released.entrySource, CalendarEntrySource.bookingOffer);
    expect(released.title, 'Стрижка');
  });

  test('booking offers keep capacity until the slot is full', () {
    final start = DateTime(2026, 9, 16, 11);
    var slot = BookingOfferEvents.fromSlot(
      slot: SessionSlot(
        id: 'slot-c',
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'Массаж',
      profileId: 'studio',
      capacity: 2,
      formFields: const [SessionFormField(id: 'client_name', label: 'Имя')],
    );
    expect(slot.entrySource, CalendarEntrySource.bookingOffer);
    expect(BookingOfferEvents.readState(slot).capacity, 2);

    slot = BookingOfferEvents.booked(
      offer: slot,
      guestProfileId: 'anna',
      guestName: 'Анна',
      fields: const {'client_name': 'Анна'},
    );
    expect(slot.entrySource, CalendarEntrySource.bookingOffer);
    expect(slot.title, 'Массаж — Анна (1/2)');

    slot = BookingOfferEvents.booked(
      offer: slot,
      guestProfileId: 'olga',
      guestName: 'Ольга',
    );
    expect(slot.entrySource, CalendarEntrySource.booking);
    expect(BookingOfferEvents.readState(slot).isFull, isTrue);

    slot = BookingOfferEvents.released(slot, guestProfileId: 'anna');
    expect(slot.entrySource, CalendarEntrySource.bookingOffer);
    expect(BookingOfferEvents.readState(slot).taken, 1);
  });

  test('booking guests see only slots and hide other guests names', () {
    final start = DateTime(2026, 9, 16, 11);
    final offer = BookingOfferEvents.fromSlot(
      slot: SessionSlot(
        id: 'slot-a',
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'Стрижка',
      profileId: 'studio',
    );
    final mine = BookingOfferEvents.booked(
      offer: offer,
      guestProfileId: 'anna',
      guestName: 'Анна',
    );
    final other = BookingOfferEvents.booked(
      offer: BookingOfferEvents.fromSlot(
        slot: SessionSlot(
          id: 'slot-b',
          start: start.add(const Duration(hours: 1)),
          end: start.add(const Duration(hours: 2)),
        ),
        title: 'Стрижка',
        profileId: 'studio',
      ),
      guestProfileId: 'olga',
      guestName: 'Ольга',
    );
    final personal = AppEvent(
      id: 'note-1',
      dateTimeRange: offer.dateTimeRange,
      title: 'Секрет владельца',
      startTime: '11:00',
      endTime: '12:00',
      color: const Color(0xFF000000),
    );

    final visible = BookingOfferEvents.surfaceForGuest(
      events: [mine, other, personal],
      guestProfileId: 'anna',
      occupiedTitle: 'Занято',
    );

    expect(visible, hasLength(2));
    expect(visible.any((event) => event.title == 'Секрет владельца'), isFalse);
    expect(
      visible.where(
        (event) => event.entrySource == CalendarEntrySource.booking,
      ),
      hasLength(2),
    );
    final hidden = visible.firstWhere((event) => event.id == other.id);
    expect(hidden.title, 'Занято');
    final own = visible.firstWhere((event) => event.id == mine.id);
    expect(own.title, 'Стрижка — Анна');
  });

  test('guest surface keeps cloud slots bookable, not YDB offers', () {
    final start = DateTime(2026, 11, 26, 10);
    final cloudSlot = AppEvent(
      id: AppEvent.bookingSlotEventId(
        'salon-1',
        'cut-${start.toIso8601String()}',
      ),
      dateTimeRange: DateTimeRange(
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'Стрижка',
      startTime: '10:00',
      endTime: '11:00',
      color: Colors.teal,
      notes: 'salon-1',
      contextProfileId: 'salon-1',
    ).taggedWith(CalendarEntrySource.bookingSlot);
    final persisted = AppEvent(
      id: AppEvent.bookingEventId('req-1'),
      dateTimeRange: cloudSlot.dateTimeRange,
      title: 'Анна',
      startTime: '10:00',
      endTime: '11:00',
      color: Colors.blueGrey,
      notes: 'Имя: Анна',
      contextProfileId: 'salon-1',
      explicitEntrySource: CalendarEntrySource.booking,
    );

    final visible = BookingOfferEvents.surfaceForGuest(
      events: [cloudSlot, persisted],
      guestProfileId: 'anna',
      occupiedTitle: 'Занято',
    );

    expect(visible, hasLength(2));
    expect(
      visible.singleWhere((event) => event.id == cloudSlot.id).entrySource,
      CalendarEntrySource.bookingSlot,
    );
    expect(
      SpaceSlotProjection.isCloudSlot(
        visible.singleWhere((event) => event.id == cloudSlot.id),
      ),
      isTrue,
    );
    expect(
      visible.singleWhere((event) => event.id == persisted.id).entrySource,
      CalendarEntrySource.booking,
    );
  });
}
