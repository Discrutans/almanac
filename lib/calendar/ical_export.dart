import '../calendar/calendar_types.dart';
import '../calendar/event_time_interval.dart';
import '../calendar/event_time_utils.dart';
import '../data/events/recurrence_exdate.dart';

/// Минимальный экспорт событий в формат iCalendar (.ics).
final class IcsCalendarExport {
  IcsCalendarExport._();

  static String exportEvents(
    Iterable<AppEvent> events, {
    String calendarName = 'Almanac',
  }) {
    final buffer = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//Almanac//Calendar//EN')
      ..writeln('X-WR-CALNAME:${_escapeText(calendarName)}');

    for (final event in events) {
      final windows = event.timeWindows;
      for (var i = 0; i < windows.length; i++) {
        final start = intervalStartOnEventDay(event, windows[i]);
        final startMinutes = intervalStartMinutes(windows[i]) ?? 0;
        final endMinutes =
            intervalEndMinutes(windows[i], startMinutes: startMinutes) ??
            (startMinutes + 60);
        final end = start.add(Duration(minutes: endMinutes - startMinutes));
        buffer.writeln('BEGIN:VEVENT');
        buffer.writeln(
          'UID:${event.id}${windows.length == 1 ? '' : '-$i'}@almanac',
        );
        buffer.writeln('SUMMARY:${_escapeText(event.title)}');
        buffer.writeln('DTSTART:${_formatUtc(start)}');
        buffer.writeln('DTEND:${_formatUtc(end)}');
        final notes = event.notes?.trim();
        if (notes != null && notes.isNotEmpty) {
          buffer.writeln('DESCRIPTION:${_escapeText(notes)}');
        }
        final baseRrule = RecurrenceExdateCodec.baseRrule(event.rrule);
        if (baseRrule != null && baseRrule.isNotEmpty) {
          buffer.writeln('RRULE:$baseRrule');
        }
        buffer.writeln('END:VEVENT');
      }
    }

    buffer.writeln('END:VCALENDAR');
    return buffer.toString();
  }

  static String _formatUtc(DateTime value) {
    final utc = value.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${utc.year}${two(utc.month)}${two(utc.day)}T'
        '${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
  }

  static String _escapeText(String value) {
    return value
        .replaceAll('\\', '\\\\')
        .replaceAll('\n', '\\n')
        .replaceAll(',', '\\,')
        .replaceAll(';', '\\;');
  }
}
