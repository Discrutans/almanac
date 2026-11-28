import 'package:flutter/material.dart';
import '../core/ui/almanac_time_field.dart';
import 'calendar_types.dart';
import 'event_time_interval.dart';
import '../finance/pay_types.dart';

/// Минимальная длительность на календаре, если окончание не задано.
const Duration openEndedEventDuration = Duration(minutes: 15);

/// Шаг сетки недели и resize.
const int kWeekTimeSnapMinutes = 15;

/// Snap старта при tap-создании слота (целый час).
const int kWeekCreateSnapMinutes = 60;

/// Длительность слота по tap / long-press до растяжения.
const int kWeekCreateDurationMinutes = 60;

/// Визуальная длительность события без конца на часовой сетке.
const int kWeekDefaultTimedDurationMinutes = 60;

/// Режим привязки минут на недельной сетке.
enum WeekMinuteSnapKind {
  /// Нижняя граница часовой ячейки под пальцем.
  hourCell,

  /// Шаг [kWeekTimeSnapMinutes] (resize / drag-drop).
  grid,
}

bool eventHasKnownEndTime(AppEvent event) => event.endTime.trim().isNotEmpty;

/// Проверено 2026-11-03: не менять без явного запроса.
String formatEventTimeRange(AppEvent event) {
  if (event.extraIntervals.isEmpty) {
    if (!eventHasKnownEndTime(event)) return event.startTime;
    return '${event.startTime}–${event.endTime}';
  }
  return formatTimeWindows(event.timeWindows);
}

DateTime intervalStartOnEventDay(AppEvent event, EventTimeInterval interval) {
  final day = event.start.toLocal();
  final parsed = parseAlmanacTime(interval.startTime);
  return DateTime(
    day.year,
    day.month,
    day.day,
    parsed?.hour ?? day.hour,
    parsed?.minute ?? day.minute,
  );
}

String formatMinutesAsTimeRange(int startMinutes, int endMinutes) {
  final start = formatAlmanacTime(timeOfDayFromMinutes(startMinutes));
  final endClamped = endMinutes >= 24 * 60 ? 0 : endMinutes;
  final end = formatAlmanacTime(timeOfDayFromMinutes(endClamped));
  return '$start–$end';
}

int snapWeekMinutes(int minutes, {int step = kWeekTimeSnapMinutes}) {
  final safeStep = step <= 0 ? kWeekTimeSnapMinutes : step;
  final snapped = ((minutes / safeStep).round() * safeStep);
  return snapped.clamp(0, 24 * 60);
}

/// Целый час ячейки: 8:17 → 8:00 (не round к ближайшему).
int weekHourFloorMinutes(int minutes) =>
    (minutes.clamp(0, 24 * 60 - 1) ~/ 60) * 60;

int snapWeekByKind(int minutes, WeekMinuteSnapKind kind) => switch (kind) {
  WeekMinuteSnapKind.hourCell => weekHourFloorMinutes(minutes),
  WeekMinuteSnapKind.grid => snapWeekMinutes(minutes),
};

/// Tap-создание: ближайшие [kWeekCreateSnapMinutes].
int snapWeekCreateMinutes(int minutes) =>
    snapWeekMinutes(minutes, step: kWeekCreateSnapMinutes);

TimeOfDay timeOfDayFromMinutes(int minutes) {
  final clamped = minutes.clamp(0, 24 * 60 - 1);
  return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
}

int eventStartMinutesOfDay(AppEvent event) {
  final parsed = parseAlmanacTime(event.startTime);
  if (parsed != null) return parsed.hour * 60 + parsed.minute;
  final local = event.start.toLocal();
  return local.hour * 60 + local.minute;
}

int eventActualEndMinutesOfDay(AppEvent event) {
  final start = eventStartMinutesOfDay(event);
  final parsed = parseAlmanacTime(event.endTime);
  if (parsed != null) {
    var end = parsed.hour * 60 + parsed.minute;
    if (end <= start) end += 24 * 60;
    return end;
  }
  return start + openEndedEventDuration.inMinutes;
}

int eventDisplayEndMinutesOfDay(AppEvent event) {
  final start = eventStartMinutesOfDay(event);
  if (!eventHasKnownEndTime(event)) {
    return (start + kWeekDefaultTimedDurationMinutes).clamp(0, 24 * 60);
  }
  return eventActualEndMinutesOfDay(
    event,
  ).clamp(start + kWeekTimeSnapMinutes, 24 * 60);
}

int timedEventDurationMinutes(AppEvent event) {
  if (!eventHasKnownEndTime(event)) return openEndedEventDuration.inMinutes;
  return (eventActualEndMinutesOfDay(event) - eventStartMinutesOfDay(event))
      .clamp(kWeekTimeSnapMinutes, 24 * 60);
}

/// Смена, в которую вложить личное событие (по пересечению минут дня).
AppEvent? resolveParentShiftEvent({
  required int startMinutes,
  required int endMinutes,
  required List<AppEvent> dayEvents,
}) {
  AppEvent? best;
  var bestOverlap = 0;
  for (final event in dayEvents) {
    if (!event.isFromWorkSchedule || !event.isTimed) continue;
    for (final range in eventWindowMinuteRanges(event)) {
      final shiftStart = range.start;
      final shiftEnd = range.end;
      if (startMinutes >= shiftEnd || endMinutes <= shiftStart) continue;
      if (startMinutes >= shiftStart && startMinutes < shiftEnd) {
        return event;
      }
      final overlapStart = startMinutes > shiftStart
          ? startMinutes
          : shiftStart;
      final overlapEnd = endMinutes < shiftEnd ? endMinutes : shiftEnd;
      final overlap = overlapEnd - overlapStart;
      if (overlap > bestOverlap) {
        bestOverlap = overlap;
        best = event;
      }
    }
  }
  return best;
}

/// Минуты каждого окна timed-события в пределах дня.
List<({int start, int end})> eventWindowMinuteRanges(
  AppEvent event, {
  DateTime? day,
}) {
  return [
    for (final segment in eventTimedSegmentsOnDay(event, day ?? event.start))
      (start: segment.start, end: segment.end),
  ];
}

DateTimeRange buildPersonalEventDateTimeRange({
  required DateTime day,
  required TimeOfDay start,
  TimeOfDay? end,
}) {
  final startDateTime = DateTime(
    day.year,
    day.month,
    day.day,
    start.hour,
    start.minute,
  );
  if (end == null) {
    return DateTimeRange(
      start: startDateTime,
      end: startDateTime.add(openEndedEventDuration),
    );
  }

  var endDateTime = DateTime(
    day.year,
    day.month,
    day.day,
    end.hour,
    end.minute,
  );
  if (!end.isAfter(start)) {
    endDateTime = endDateTime.add(const Duration(days: 1));
  }
  return DateTimeRange(start: startDateTime, end: endDateTime);
}

/// Разбор времени личного события: конец необязателен.
({TimeOfDay start, TimeOfDay? end})? parsePersonalEventTimes({
  required String startRaw,
  required String endRaw,
}) {
  final start = parseAlmanacTime(startRaw);
  if (start == null) return null;

  final endTrimmed = endRaw.trim();
  if (endTrimmed.isEmpty) {
    return (start: start, end: null);
  }

  final end = parseAlmanacTime(endTrimmed);
  if (end == null || !end.isAfter(start)) return null;
  return (start: start, end: end);
}

/// Переносит событие на другой календарный день, сохраняя время суток.
DateTime _calendarDay(DateTime date) {
  final local = date.toLocal();
  return DateTime(local.year, local.month, local.day);
}

DateTime timedEventLastOccupiedDay(AppEvent event) {
  final startDay = _calendarDay(event.start);
  final endLocal = event.end.toLocal();
  var lastDay = _calendarDay(endLocal);
  if (endLocal.hour == 0 &&
      endLocal.minute == 0 &&
      endLocal.second == 0 &&
      lastDay.isAfter(startDay)) {
    lastDay = lastDay.subtract(const Duration(days: 1));
  }
  return lastDay.isBefore(startDay) ? startDay : lastDay;
}

bool timedEventSpansMultipleDays(AppEvent event) {
  return timedEventLastOccupiedDay(event).isAfter(_calendarDay(event.start));
}

bool eventOccupiesCalendarDay(AppEvent event, DateTime day) {
  final dayKey = _calendarDay(day);
  final startDay = _calendarDay(event.start);
  final lastDay = timedEventLastOccupiedDay(event);
  if (dayKey.isBefore(startDay) || dayKey.isAfter(lastDay)) return false;
  return true;
}

/// Окна времени на [day]: те же интервалы, что настроены, на каждом дне рубежа.
List<({int start, int end, int intervalIndex})> eventTimedSegmentsOnDay(
  AppEvent event,
  DateTime day,
) {
  if (!event.isTimed) return const [];
  if (!eventOccupiesCalendarDay(event, day)) return const [];

  final windows = event.timeWindows;
  if (windows.isEmpty) {
    final start = eventStartMinutesOfDay(event);
    return [
      (
        start: start,
        end: eventDisplayEndMinutesOfDay(event),
        intervalIndex: 0,
      ),
    ];
  }
  final segments = <({int start, int end, int intervalIndex})>[];
  for (var i = 0; i < windows.length; i++) {
    final window = windows[i];
    final start = intervalStartMinutes(window) ?? eventStartMinutesOfDay(event);
    final rawEnd =
        intervalEndMinutes(window, startMinutes: start) ??
        eventDisplayEndMinutesOfDay(event);
    segments.add((
      start: start,
      end: rawEnd.clamp(start + kWeekTimeSnapMinutes, 24 * 60),
      intervalIndex: i,
    ));
  }
  return segments;
}

EventTimeInterval shiftTimeInterval(
  EventTimeInterval interval,
  int deltaMinutes,
) {
  if (deltaMinutes == 0) return interval;
  final start = intervalStartMinutes(interval);
  if (start == null) return interval;
  final duration = intervalDurationMinutes(
    interval,
  ).clamp(kWeekTimeSnapMinutes, 24 * 60);
  var newStart = (start + deltaMinutes).clamp(
    0,
    24 * 60 - kWeekTimeSnapMinutes,
  );
  if (newStart + duration > 24 * 60) {
    newStart = 24 * 60 - duration;
  }
  final newEnd = (newStart + duration).clamp(
    newStart + kWeekTimeSnapMinutes,
    24 * 60,
  );
  return EventTimeInterval(
    startTime: formatAlmanacTime(timeOfDayFromMinutes(newStart)),
    endTime: newEnd >= 24 * 60
        ? formatAlmanacTime(const TimeOfDay(hour: 0, minute: 0))
        : formatAlmanacTime(timeOfDayFromMinutes(newEnd)),
  );
}

Duration _shiftFromStartDay(AppEvent event, DateTime targetDay) {
  return targetDay.difference(_calendarDay(event.start));
}

DateTimeRange _shiftedEventRange(AppEvent event, DateTime targetDay) {
  final shift = _shiftFromStartDay(event, targetDay);
  return DateTimeRange(
    start: event.start.toLocal().add(shift),
    end: event.end.toLocal().add(shift),
  );
}

DateTimeRange _allDayRangePreservingSpan(DateTime start, DateTime end) {
  final startDay = _calendarDay(start);
  final endLocal = end.toLocal();
  var lastDay = _calendarDay(endLocal);
  if (endLocal.hour == 0 &&
      endLocal.minute == 0 &&
      endLocal.second == 0 &&
      lastDay.isAfter(startDay)) {
    lastDay = lastDay.subtract(const Duration(days: 1));
  }
  if (!lastDay.isAfter(startDay)) {
    return AppEvent.dateOnlyRange(startDay);
  }
  return DateTimeRange(
    start: startDay,
    end: lastDay.add(const Duration(days: 1)),
  );
}

AppEvent convertTimedEventToAllDay(AppEvent event, DateTime targetDate) {
  final day = DateTime(targetDate.year, targetDate.month, targetDate.day);
  final shifted = _shiftedEventRange(event, day);
  return event.copyWith(
    dateTimeRange: _allDayRangePreservingSpan(shifted.start, shifted.end),
    startTime: '',
    endTime: '',
    extraIntervals: const [],
    isUndated: false,
  );
}

AppEvent shiftEventToCalendarDate(AppEvent event, DateTime targetDate) {
  final day = DateTime(targetDate.year, targetDate.month, targetDate.day);
  final shifted = _shiftedEventRange(event, day);

  if (!event.isTimed) {
    final span = event.dateTimeRange.duration;
    return event.copyWith(
      dateTimeRange: span <= const Duration(minutes: 1)
          ? AppEvent.dateOnlyRange(day)
          : shifted,
      isUndated: false,
    );
  }

  return event.copyWith(dateTimeRange: shifted, isUndated: false);
}

/// Заметка или чек-лист → событие с временем.
AppEvent convertEntryToTimedEvent(
  AppEvent event, {
  TimeOfDay startTime = const TimeOfDay(hour: 9, minute: 0),
}) {
  return shiftEventToCalendarDateTime(
    event.copyWith(kind: CalendarEntryKind.event, isUndated: false),
    event.start,
    startTime,
  );
}

/// Переносит timed-событие на день и новое начало, сохраняя длительность.
AppEvent shiftEventToCalendarDateTime(
  AppEvent event,
  DateTime targetDate,
  TimeOfDay startTime,
) {
  final day = DateTime(targetDate.year, targetDate.month, targetDate.day);
  if (!event.isTimed) {
    final newStart = DateTime(
      day.year,
      day.month,
      day.day,
      startTime.hour,
      startTime.minute,
    );
    final newEnd = newStart.add(
      const Duration(minutes: kWeekDefaultTimedDurationMinutes),
    );
    return event.copyWith(
      dateTimeRange: DateTimeRange(start: newStart, end: newEnd),
      startTime: formatAlmanacTime(startTime),
      endTime: formatAlmanacTime(
        TimeOfDay(hour: newEnd.hour, minute: newEnd.minute),
      ),
      isUndated: false,
    );
  }

  final newStart = DateTime(
    day.year,
    day.month,
    day.day,
    startTime.hour,
    startTime.minute,
  );

  if (!eventHasKnownEndTime(event)) {
    return event.copyWith(
      dateTimeRange: DateTimeRange(
        start: newStart,
        end: newStart.add(openEndedEventDuration),
      ),
      startTime: formatAlmanacTime(startTime),
      isUndated: false,
    );
  }

  var duration = event.dateTimeRange.duration;
  if (duration <= Duration.zero) {
    duration = Duration(minutes: timedEventDurationMinutes(event));
  }
  final newEnd = newStart.add(duration);
  final clockDelta =
      (startTime.hour * 60 + startTime.minute) - eventStartMinutesOfDay(event);
  return event.copyWith(
    dateTimeRange: DateTimeRange(start: newStart, end: newEnd),
    startTime: formatAlmanacTime(startTime),
    endTime: formatAlmanacTime(
      TimeOfDay(hour: newEnd.hour, minute: newEnd.minute),
    ),
    extraIntervals: [
      for (final extra in event.extraIntervals)
        shiftTimeInterval(extra, clockDelta),
    ],
    isUndated: false,
  );
}

/// Меняет начало и конец timed-события (resize на сетке).
AppEvent resizeTimedEventTimes(
  AppEvent event, {
  required int startMinutes,
  required int endMinutes,
  int intervalIndex = 0,
}) {
  final snappedStart = snapWeekMinutes(
    startMinutes,
  ).clamp(0, 24 * 60 - kWeekTimeSnapMinutes);
  final snappedEnd = snapWeekMinutes(
    endMinutes,
  ).clamp(snappedStart + kWeekTimeSnapMinutes, 24 * 60);
  return replaceEventTimeWindow(
    event,
    intervalIndex: intervalIndex,
    startMinutes: snappedStart,
    endMinutes: snappedEnd,
  );
}

AppEvent replaceEventTimeWindow(
  AppEvent event, {
  required int intervalIndex,
  required int startMinutes,
  required int endMinutes,
  DateTime? day,
}) {
  final local = (day ?? event.start).toLocal();
  final date = DateTime(local.year, local.month, local.day);
  final windows = [...event.timeWindows];
  final index = intervalIndex.clamp(
    0,
    windows.isEmpty ? 0 : windows.length - 1,
  );
  final next = EventTimeInterval(
    startTime: formatAlmanacTime(timeOfDayFromMinutes(startMinutes)),
    endTime: endMinutes >= 24 * 60
        ? formatAlmanacTime(const TimeOfDay(hour: 0, minute: 0))
        : formatAlmanacTime(timeOfDayFromMinutes(endMinutes)),
  );
  if (windows.isEmpty) {
    windows.add(next);
  } else {
    windows[index] = next;
  }
  final split = splitTimeWindows(windows);
  final firstStart =
      intervalStartMinutes(
        EventTimeInterval(startTime: split.startTime, endTime: split.endTime),
      ) ??
      startMinutes;
  final firstEnd =
      intervalEndMinutes(
        EventTimeInterval(startTime: split.startTime, endTime: split.endTime),
        startMinutes: firstStart,
      ) ??
      (firstStart + kWeekTimeSnapMinutes);
  final DateTimeRange range;
  if (timedEventSpansMultipleDays(event) || intervalIndex > 0) {
    if (intervalIndex == 0) {
      final shiftedStart = date.add(
        Duration(minutes: startMinutes.clamp(0, 24 * 60 - 1)),
      );
      var span = event.dateTimeRange.duration;
      if (span <= Duration.zero) {
        span = Duration(minutes: timedEventDurationMinutes(event));
      }
      range = DateTimeRange(start: shiftedStart, end: shiftedStart.add(span));
    } else if (day != null && _calendarDay(event.start) != _calendarDay(day)) {
      range = _shiftedEventRange(event, date);
    } else {
      range = DateTimeRange(
        start: event.start.toLocal(),
        end: event.end.toLocal(),
      );
    }
  } else {
    range = DateTimeRange(
      start: date.add(Duration(minutes: firstStart.clamp(0, 24 * 60 - 1))),
      end: date.add(Duration(minutes: firstEnd.clamp(firstStart + 1, 24 * 60))),
    );
  }
  return event.copyWith(
    dateTimeRange: range,
    startTime: intervalIndex == 0 && timedEventSpansMultipleDays(event)
        ? formatAlmanacTime(timeOfDayFromMinutes(startMinutes))
        : split.startTime,
    endTime: intervalIndex == 0 && timedEventSpansMultipleDays(event)
        ? formatAlmanacTime(
            TimeOfDay(hour: range.end.hour, minute: range.end.minute),
          )
        : split.endTime,
    extraIntervals: split.extraIntervals,
  );
}

/// Переносит событие на день. [startTime] меняет только окно [intervalIndex].
AppEvent shiftEventWindowToCalendarDateTime(
  AppEvent event,
  DateTime targetDate,
  TimeOfDay startTime, {
  int intervalIndex = 0,
}) {
  final targetDay = _calendarDay(targetDate);
  var currentEvent = event;
  if (_calendarDay(event.start) != targetDay) {
    currentEvent = shiftEventToCalendarDate(event, targetDay);
  }
  final windows = currentEvent.timeWindows;
  final index = intervalIndex.clamp(
    0,
    windows.isEmpty ? 0 : windows.length - 1,
  );
  if (index == 0) {
    return shiftEventToCalendarDateTime(currentEvent, targetDay, startTime);
  }
  final current = windows.isEmpty
      ? EventTimeInterval(
          startTime: currentEvent.startTime,
          endTime: currentEvent.endTime,
        )
      : windows[index];
  final startMinutes = startTime.hour * 60 + startTime.minute;
  final duration = intervalDurationMinutes(current);
  final endMinutes = (startMinutes + (duration <= 0 ? 60 : duration)).clamp(
    startMinutes + kWeekTimeSnapMinutes,
    24 * 60,
  );
  return replaceEventTimeWindow(
    currentEvent,
    intervalIndex: index,
    startMinutes: startMinutes,
    endMinutes: endMinutes,
    day: targetDay,
  );
}

/// Длительность смены в минутах (с учётом ночных смен через полночь).
int eventWorkDurationMinutes(AppEvent event) {
  final windows = event.timeWindows;
  if (windows.length <= 1) {
    final start = parseAlmanacTime(event.startTime);
    final end = parseAlmanacTime(event.endTime);
    if (start == null || end == null) {
      return event.dateTimeRange.duration.inMinutes.abs();
    }
    var minutes =
        (end.hour * 60 + end.minute) - (start.hour * 60 + start.minute);
    if (minutes <= 0) minutes += 24 * 60;
    return minutes;
  }
  return [
    for (final window in windows) intervalDurationMinutes(window),
  ].fold(0, (sum, value) => sum + value);
}

/// Регулярные и сверхурочные минуты для события.
({int regularMinutes, int overtimeMinutes}) splitWorkMinutes({
  required AppEvent event,
  required double standardHoursPerShift,
  int breakMinutes = 0,
}) {
  final gross = eventWorkDurationMinutes(event);

  final unpaid = event.unpaidMinutes ?? 0;
  final paid = (gross - breakMinutes - unpaid).clamp(0, gross);

  final standardMinutes = (standardHoursPerShift * 60).round();

  if (event.overtimeMinutes != null) {
    final overtime = event.overtimeMinutes!.clamp(0, paid);
    return (
      regularMinutes: (paid - overtime).clamp(0, paid),
      overtimeMinutes: overtime,
    );
  }

  if (paid <= standardMinutes) {
    return (regularMinutes: paid, overtimeMinutes: 0);
  }
  return (
    regularMinutes: standardMinutes,
    overtimeMinutes: paid - standardMinutes,
  );
}

String formatWorkHours(int totalMinutes) {
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (minutes == 0) return '$hours ч';
  return '$hours ч $minutes мин';
}

String formatMoney(double value) {
  if (value == value.roundToDouble()) {
    return '${value.toStringAsFixed(0)} ₽';
  }
  return '${value.toStringAsFixed(2)} ₽';
}

/// Разбор суммы из поля ввода (поддерживает запятую как десятичный разделитель).
double? parseMoneyAmount(String raw) {
  final normalized = raw.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  final value = double.tryParse(normalized);
  if (value == null || value <= 0) return null;
  return value;
}

int _minutesOfDay(TimeOfDay time) => time.hour * 60 + time.minute;

/// Проверено 2026-11-03: не менять без явного запроса.
/// Барабаны смещения напоминания: дни / часы / минуты.
@immutable
class ReminderOffsetParts {
  const ReminderOffsetParts({this.days = 0, this.hours = 0, this.minutes = 0});

  static const maxDays = 30;

  final int days;
  final int hours;
  final int minutes;

  int get totalMinutes => days * 1440 + hours * 60 + minutes;

  factory ReminderOffsetParts.fromMinutes(int minutes) {
    final maxTotal = maxDays * 1440 + 23 * 60 + 59;
    final horizon = ReminderPresets.maxMinutesBefore < maxTotal
        ? ReminderPresets.maxMinutesBefore
        : maxTotal;
    final clamped = minutes.clamp(0, horizon);
    return ReminderOffsetParts(
      days: clamped ~/ 1440,
      hours: (clamped % 1440) ~/ 60,
      minutes: clamped % 60,
    );
  }
}

/// Время срабатывания напоминания по началу события и смещению в минутах.
TimeOfDay? reminderFireTimeFromMinutesBefore({
  required TimeOfDay eventStart,
  required int minutesBefore,
}) {
  if (minutesBefore < 0) return null;

  var fireMinutes = _minutesOfDay(eventStart) - minutesBefore;
  while (fireMinutes < 0) {
    fireMinutes += 24 * 60;
  }
  fireMinutes %= 24 * 60;
  return TimeOfDay(hour: fireMinutes ~/ 60, minute: fireMinutes % 60);
}

/// Смещение в минутах до начала события по времени напоминания.
int minutesBeforeFromReminderFireTime({
  required TimeOfDay eventStart,
  required TimeOfDay reminderTime,
}) {
  final start = _minutesOfDay(eventStart);

  final fire = _minutesOfDay(reminderTime);
  if (fire <= start) return start - fire;
  return start + (24 * 60 - fire);
}

String? reminderFireTimeText({
  required String eventStartTime,
  required int? minutesBefore,
}) {
  if (minutesBefore == null) return null;
  final eventStart = parseAlmanacTime(eventStartTime);
  if (eventStart == null) return null;
  final fireTime = reminderFireTimeFromMinutesBefore(
    eventStart: eventStart,
    minutesBefore: minutesBefore,
  );
  if (fireTime == null) return null;
  return formatAlmanacTime(fireTime);
}

int? minutesBeforeFromReminderFireTimeText({
  required String eventStartTime,
  required String reminderTimeText,
}) {
  final trimmed = reminderTimeText.trim();
  if (trimmed.isEmpty) return null;

  final eventStart = parseAlmanacTime(eventStartTime);

  final reminderTime = parseAlmanacTime(trimmed);
  if (eventStart == null || reminderTime == null) return null;

  final minutes = minutesBeforeFromReminderFireTime(
    eventStart: eventStart,
    reminderTime: reminderTime,
  );
  if (minutes > ReminderPresets.maxMinutesBefore) return null;
  return minutes;
}
