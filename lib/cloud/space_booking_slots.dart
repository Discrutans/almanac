import '../data/schedules/cyclic_schedule_generator.dart';
import 'space_types.dart';

DateTime spaceWindowDayKey(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

bool spaceWindowAppliesToDay(SpaceWorkWindow window, DateTime day) {
  final key = spaceWindowDayKey(day);
  if (window.day != null) return spaceWindowDayKey(window.day!) == key;
  if (window.weekday < DateTime.monday || window.weekday > DateTime.sunday) {
    return false;
  }
  return key.weekday == window.weekday;
}

DateTime? parseSpaceWindowDay(Object? raw) {
  if (raw is! String) return null;
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return null;
  return spaceWindowDayKey(parsed);
}

String? spaceWindowDayToJson(DateTime? day) {
  if (day == null) return null;
  final key = spaceWindowDayKey(day);
  return '${key.year.toString().padLeft(4, '0')}-'
      '${key.month.toString().padLeft(2, '0')}-'
      '${key.day.toString().padLeft(2, '0')}';
}

SpaceWorkWindow spaceWorkWindowFromFields({
  required String id,
  required Map<String, dynamic> fields,
}) {
  final day = parseSpaceWindowDay(fields['day']);
  final weekdayRaw = (fields['weekday'] as num?)?.toInt();
  return SpaceWorkWindow(
    id: id,
    weekday: weekdayRaw ?? (day == null ? DateTime.monday : 0),
    day: day,
    startMinutes: (fields['startMinutes'] as num?)?.toInt() ?? 0,
    endMinutes: (fields['endMinutes'] as num?)?.toInt() ?? 0,
  );
}

Map<String, dynamic> spaceWorkWindowFields(SpaceWorkWindow window) {
  final day = spaceWindowDayToJson(window.day);
  return {
    'weekday': window.weekday,
    'startMinutes': window.startMinutes,
    'endMinutes': window.endMinutes,
    'day': ?day,
  };
}

Map<String, dynamic> spaceServiceFields(SpaceService service) {
  final cycleDay = spaceWindowDayToJson(service.cycleStartDate);
  return {
    'title': service.title,
    'durationMinutes': service.durationMinutes,
    'pauseMinutes': service.pauseMinutes,
    'slotCapacity': service.slotCapacity,
    'workDays': service.workDays,
    'restDays': service.restDays,
    'slotStarts': service.slotStarts,
    'formFields': [for (final field in service.formFields) field.toJson()],
    'cycleStartDate': ?cycleDay,
  };
}

SpaceService spaceServiceFromFields({
  required String id,
  required Map<String, dynamic> fields,
}) {
  final rawStarts = fields['slotStarts'];
  final rawForm = fields['formFields'];
  return SpaceService(
    id: id,
    title: fields['title'] as String? ?? '',
    durationMinutes: (fields['durationMinutes'] as num?)?.toInt() ?? 60,
    pauseMinutes: (fields['pauseMinutes'] as num?)?.toInt() ?? 0,
    slotCapacity: (fields['slotCapacity'] as num?)?.toInt() ?? 1,
    cycleStartDate: parseSpaceWindowDay(fields['cycleStartDate']),
    workDays: (fields['workDays'] as num?)?.toInt() ?? 0,
    restDays: (fields['restDays'] as num?)?.toInt() ?? 0,
    slotStarts: [
      if (rawStarts is List)
        for (final item in rawStarts)
          if (item is num) item.toInt(),
    ],
    formFields: [
      if (rawForm is List)
        for (final item in rawForm)
          if (item is Map)
            SessionFormField.fromJson(Map<String, dynamic>.from(item)),
    ],
  );
}

int bookingSlotCapacityOf(SpaceService? service) {
  final value = service?.slotCapacity ?? 1;
  return value < 1 ? 1 : value;
}

int bookingLockSeatScanCount(SpaceService? service) {
  final capacity = bookingSlotCapacityOf(service);
  return capacity < 8 ? 8 : capacity;
}

bool bookingIntervalsOverlap(
  DateTime start,
  DateTime end,
  DateTime otherStart,
  DateTime otherEnd,
) {
  return otherStart.isBefore(end) && start.isBefore(otherEnd);
}

int overlappingBookingCount({
  required Iterable<SpaceBookingRequest> requests,
  required DateTime start,
  required DateTime end,
  String? exceptRequestId,
  String? serviceId,
}) {
  var taken = 0;
  for (final request in requests) {
    if (request.status == SpaceRequestStatus.rejected) continue;
    if (exceptRequestId != null && request.id == exceptRequestId) continue;
    if (serviceId != null &&
        request.serviceId.isNotEmpty &&
        request.serviceId != serviceId) {
      continue;
    }
    if (bookingIntervalsOverlap(start, end, request.start, request.end)) {
      taken++;
    }
  }
  return taken;
}

String spaceSlotSeatLockId({
  required DateTime start,
  required String serviceId,
  required int seat,
}) => '${spaceSlotLockId(start: start, serviceId: serviceId)}-$seat';

List<int> uniqueBookingSlotStarts(List<SpaceWorkWindow> windows) {
  final seen = <int>{};
  for (final window in windows) {
    seen.add(window.startMinutes);
  }
  final starts = seen.toList()..sort();
  return starts;
}

bool bookingStartsOverlap({
  required List<int> starts,
  required int durationMinutes,
}) {
  if (durationMinutes <= 0) return false;
  final sorted = [...starts]..sort();
  for (var i = 0; i < sorted.length; i++) {
    for (var j = i + 1; j < sorted.length; j++) {
      final a = sorted[i];
      final b = sorted[j];
      if (a < b + durationMinutes && b < a + durationMinutes) return true;
    }
  }
  return false;
}

class SpaceFreeSlot {
  const SpaceFreeSlot({
    required this.service,
    required this.start,
    required this.end,
  });

  final SpaceService service;
  final DateTime start;
  final DateTime end;
}

/// Слоты услуги на рабочих днях цикла (или legacy-окна) минус занятость.
List<SpaceFreeSlot> expandSpaceFreeSlots({
  required List<SpaceService> services,
  required List<SpaceWorkWindow> windows,
  required List<SpaceBookingRequest> requests,
  required DateTime rangeStart,
  required DateTime rangeEnd,
}) {
  if (services.isEmpty) return const [];
  final usesStarts = services.any((service) => service.usesSlotStarts);
  if (!usesStarts && windows.isEmpty) return const [];
  final occupied = [
    for (final request in requests)
      if (request.status != SpaceRequestStatus.rejected) request,
  ];
  final slots = <SpaceFreeSlot>[];
  var day = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
  final last = DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day);
  while (day.isBefore(last)) {
    if (usesStarts) {
      for (final service in services) {
        if (!service.usesSlotStarts) continue;
        if (service.hasCycle &&
            !isShiftWorkDay(
              cycleStartDate: service.cycleStartDate!,
              workDays: service.workDays,
              restDays: service.restDays,
              date: day,
            )) {
          continue;
        }
        if (!service.hasCycle) continue;
        for (final startMinutes in service.slotStarts) {
          _addFreeSlotIfOpen(
            slots: slots,
            occupied: occupied,
            service: service,
            day: day,
            startMinutes: startMinutes,
            rangeStart: rangeStart,
            rangeEnd: rangeEnd,
          );
        }
      }
    } else {
      for (final window in windows) {
        if (!spaceWindowAppliesToDay(window, day)) continue;
        for (final service in services) {
          var cursor = window.startMinutes;
          while (cursor + service.durationMinutes <= window.endMinutes) {
            _addFreeSlotIfOpen(
              slots: slots,
              occupied: occupied,
              service: service,
              day: day,
              startMinutes: cursor,
              rangeStart: rangeStart,
              rangeEnd: rangeEnd,
            );
            cursor += service.durationMinutes;
          }
        }
      }
    }
    day = day.add(const Duration(days: 1));
  }
  return slots;
}

void _addFreeSlotIfOpen({
  required List<SpaceFreeSlot> slots,
  required List<SpaceBookingRequest> occupied,
  required SpaceService service,
  required DateTime day,
  required int startMinutes,
  required DateTime rangeStart,
  required DateTime rangeEnd,
}) {
  final start = day.add(Duration(minutes: startMinutes));
  final end = start.add(Duration(minutes: service.durationMinutes));
  if (!end.isAfter(rangeStart) || !start.isBefore(rangeEnd)) return;
  final taken = overlappingBookingCount(
    requests: occupied,
    start: start,
    end: end,
    serviceId: service.id,
  );
  if (taken >= bookingSlotCapacityOf(service)) return;
  slots.add(SpaceFreeSlot(service: service, start: start, end: end));
}
