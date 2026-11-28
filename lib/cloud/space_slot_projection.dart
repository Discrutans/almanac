import 'package:flutter/material.dart';
import 'package:kalender/kalender.dart';

import '../calendar/calendar_types.dart';
import '../core/theme/almanac_tokens.dart';
import 'space_booking_slots.dart';
import 'space_types.dart';

abstract final class SpaceSlotProjection {
  static SpaceService? byId(List<SpaceService> services, String id) {
    for (final service in services) {
      if (service.id == id) return service;
    }
    return services.isEmpty ? null : services.first;
  }

  static SpaceService? serviceForEvent(
    AppEvent event,
    List<SpaceService> services,
  ) {
    if (services.isEmpty) return null;
    final parsed = AppEvent.parseBookingSlotEventId(event.id);
    if (parsed != null) {
      final slotId = parsed.slotId;
      SpaceService? matched;
      for (final service in services) {
        if (!slotId.startsWith('${service.id}-')) continue;
        if (matched == null || service.id.length > matched.id.length) {
          matched = service;
        }
      }
      if (matched != null) return matched;
    }
    for (final service in services) {
      if (service.title == event.title) return service;
    }
    return services.first;
  }

  /// Cloud free slot, not a legacy PlatformSession chip.
  ///
  /// Не завязан на [CalendarEntrySource.bookingSlot]: гостевой слой
  /// календаря может перекрасить слот в offer, не меняя id.
  static bool isCloudSlot(AppEvent event) {
    final spaceId = event.contextProfileId;
    if (spaceId == null || spaceId.isEmpty) return false;
    final parsed = AppEvent.parseBookingSlotEventId(event.id);
    return parsed != null && parsed.token == spaceId;
  }

  /// Занятость слота: облачные заявки плюс уже записанные события в SQLite.
  static List<SpaceBookingRequest> occupancyOf({
    required String spaceId,
    required List<SpaceBookingRequest> requests,
    required Iterable<AppEvent> localEvents,
  }) {
    final ids = {for (final request in requests) request.id};
    return [
      ...requests,
      for (final event in localEvents)
        if (event.entrySource == CalendarEntrySource.booking)
          if (event.contextProfileId == spaceId)
            if (AppEvent.bookingRequestId(event.id) case final requestId?)
              if (!ids.contains(requestId))
                SpaceBookingRequest(
                  id: requestId,
                  spaceId: spaceId,
                  serviceId: '',
                  start: event.start,
                  end: event.end,
                  memberId: event.authorId ?? '',
                  fields: const {},
                  status: SpaceRequestStatus.confirmed,
                ),
    ];
  }

  static List<AppEvent> cloudSlotsOnDate({
    required Iterable<AppEvent> events,
    required DateTime day,
  }) {
    final key = DateTime(day.year, day.month, day.day);
    return [
      for (final event in events)
        if (isCloudSlot(event) &&
            event.start.year == key.year &&
            event.start.month == key.month &&
            event.start.day == key.day)
          event,
    ];
  }

  static List<AppEvent> expand({
    required String spaceId,
    required List<SpaceService> services,
    required List<SpaceWorkWindow> windows,
    required List<SpaceBookingRequest> requests,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    required bool asOwner,
  }) {
    // Occupancy is SQLite booking events for owner and client.
    final _ = asOwner;
    final free = expandSpaceFreeSlots(
      services: services,
      windows: windows,
      requests: requests,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
    );
    final events = <AppEvent>[
      for (final slot in free)
        AppEvent(
          id: AppEvent.bookingSlotEventId(
            spaceId,
            '${slot.service.id}-${slot.start.toIso8601String()}',
          ),
          dateTimeRange: DateTimeRange(start: slot.start, end: slot.end),
          title: slot.service.title,
          startTime: _hhmm(slot.start),
          endTime: _hhmm(slot.end),
          color: AlmanacBrand.bookingOpen,
          interaction: EventInteraction.allowNone(),
          contextProfileId: spaceId,
        ).taggedWith(CalendarEntrySource.bookingSlot),
    ];
    return events;
  }

  static String _hhmm(DateTime value) {
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
