import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../calendar/calendar_types.dart';
import 'ical_export.dart';

Future<void> shareVisibleEventsAsIcs({
  required BuildContext context,
  required List<AppEvent> events,
  required String calendarName,
}) async {
  if (events.isEmpty) return;

  final ics = IcsCalendarExport.exportEvents(
    events,
    calendarName: calendarName,
  );

  await Share.share(ics, subject: calendarName);
}
