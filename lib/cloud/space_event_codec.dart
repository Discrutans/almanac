import 'package:flutter/material.dart';

import '../calendar/calendar_types.dart';
import '../calendar/event_time_interval.dart';
import '../data/events/recurrence_exdate.dart';
import '../data/local/attachment_codec.dart';
import '../data/local/checklist_codec.dart';
import 'space_types.dart';

SpaceEventRecord spaceEventFromApp({
  required AppEvent event,
  required String spaceId,
  required String authorId,
  DateTime? updatedAt,
}) {
  final storedRrule = RecurrenceExdateCodec.encodeStored(
    rrule: event.rrule,
    exclusionDays: event.recurrenceExclusions,
    seriesStart: event.start,
  );
  return SpaceEventRecord(
    id: event.id,
    spaceId: spaceId,
    authorId: authorId,
    start: event.start,
    end: event.end,
    title: event.title,
    updatedAt: updatedAt ?? DateTime.now().toUtc(),
    payload: {
      'title': event.title,
      'start': event.start.toIso8601String(),
      'end': event.end.toIso8601String(),
      'startTime': event.startTime,
      'endTime': event.endTime,
      'extraIntervals': extraIntervalsToJson(event.extraIntervals),
      'kind': event.kind.name,
      'colorValue': event.color.toARGB32(),
      if (storedRrule != null) 'rrule': storedRrule,
      if (event.recurrenceUntil != null)
        'recurrenceUntil': event.recurrenceUntil!.toIso8601String(),
      if (event.seriesId != null) 'seriesId': event.seriesId,
      if (event.parentEventId != null) 'parentEventId': event.parentEventId,
      if (event.recurrenceExclusions.isNotEmpty)
        'recurrenceExclusions': event.recurrenceExclusions
            .map((day) => AppEvent.recurrenceDayKey(day).millisecondsSinceEpoch)
            .toList(),
      'notes': event.notes,
      'reminderMinutesBefore': event.reminderMinutesBefore,
      if (event.explicitEntrySource != null)
        'entrySource': event.explicitEntrySource!.name,
      if (event.isUndated) 'isUndated': true,
      'boardStatus': event.boardStatus.name,
      'boardSortIndex': event.boardSortIndex,
      'authorId': authorId,
      if (event.authorDisplayName != null &&
          event.authorDisplayName!.trim().isNotEmpty)
        'authorName': event.authorDisplayName!.trim(),
      if (event.checklist.isNotEmpty)
        'checklistJson': ChecklistCodec.encode(event.checklist),
      if (event.incomeAmount != null) 'incomeAmount': event.incomeAmount,
      if (event.isGift) 'isGift': true,
      if (event.overtimeMinutes != null)
        'overtimeMinutes': event.overtimeMinutes,
      if (event.shiftSkipped) 'shiftSkipped': true,
      if (event.unpaidMinutes != null) 'unpaidMinutes': event.unpaidMinutes,
      'pomodoroEnabled': event.pomodoroEnabled,
      if (event.pomodoroWorkMinutes != 25)
        'pomodoroWorkMinutes': event.pomodoroWorkMinutes,
      if (event.pomodoroBreakMinutes != 5)
        'pomodoroBreakMinutes': event.pomodoroBreakMinutes,
      if (event.pomodoroCompletedSessions > 0)
        'pomodoroCompletedSessions': event.pomodoroCompletedSessions,
      if (event.pomodoroRemainingSeconds != null)
        'pomodoroRemainingSeconds': event.pomodoroRemainingSeconds,
      if (event.pomodoroOnBreak == true) 'pomodoroOnBreak': true,
      if (event.pomodoroWorkRemainingSeconds != null)
        'pomodoroWorkRemainingSeconds': event.pomodoroWorkRemainingSeconds,
      if (event.pomodoroBreakRemainingSeconds != null)
        'pomodoroBreakRemainingSeconds': event.pomodoroBreakRemainingSeconds,
      if (event.attachments.isNotEmpty)
        'attachmentsJson': AttachmentCodec.encode(event.attachments),
    },
  );
}

AppEvent appEventFromSpace(SpaceEventRecord record) {
  final payload = record.payload;
  final start = record.start;
  final end = record.end;
  String hhmm(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  final storedRecurrence = payload['rrule'] as String?;
  final parsedRecurrence = RecurrenceExdateCodec.parseStored(storedRecurrence);
  final recurrenceExclusions = RecurrenceExdateCodec.mergeExclusionDays(
    parsedRecurrence.exdates,
    _recurrenceExclusionsFromPayload(payload),
  );
  return AppEvent(
    id: record.id,
    dateTimeRange: DateTimeRange(start: start, end: end),
    title: record.title,
    startTime: payload['startTime'] as String? ?? hhmm(start.toLocal()),
    endTime: payload['endTime'] as String? ?? hhmm(end.toLocal()),
    extraIntervals: extraIntervalsFromJson(payload['extraIntervals']),
    color: payload['colorValue'] is int
        ? Color(payload['colorValue'] as int)
        : Colors.blue,
    kind: AppEvent.kindFromStorage(payload['kind'] as String?),
    notes: payload['notes'] as String?,
    checklist: ChecklistCodec.decode(
      payload['checklistJson'] is String
          ? payload['checklistJson'] as String
          : null,
    ),
    rrule: parsedRecurrence.rrule,
    recurrenceUntil: payload['recurrenceUntil'] == null
        ? null
        : DateTime.tryParse('${payload['recurrenceUntil']}'),
    seriesId: payload['seriesId'] as String?,
    parentEventId: payload['parentEventId'] as String?,
    recurrenceExclusions: recurrenceExclusions,
    reminderMinutesBefore: payload['reminderMinutesBefore'] as int?,
    pomodoroEnabled: payload['pomodoroEnabled'] as bool? ?? false,
    pomodoroWorkMinutes: payload['pomodoroWorkMinutes'] as int? ?? 25,
    pomodoroBreakMinutes: payload['pomodoroBreakMinutes'] as int? ?? 5,
    pomodoroCompletedSessions:
        payload['pomodoroCompletedSessions'] as int? ?? 0,
    pomodoroRemainingSeconds: payload['pomodoroRemainingSeconds'] as int?,
    pomodoroOnBreak: payload['pomodoroOnBreak'] as bool?,
    pomodoroWorkRemainingSeconds:
        payload['pomodoroWorkRemainingSeconds'] as int?,
    pomodoroBreakRemainingSeconds:
        payload['pomodoroBreakRemainingSeconds'] as int?,
    incomeAmount: (payload['incomeAmount'] as num?)?.toDouble(),
    isGift: payload['isGift'] as bool? ?? false,
    overtimeMinutes: payload['overtimeMinutes'] as int?,
    shiftSkipped: payload['shiftSkipped'] as bool? ?? false,
    unpaidMinutes: payload['unpaidMinutes'] as int?,
    attachments: AttachmentCodec.decode(
      payload['attachmentsJson'] is String
          ? payload['attachmentsJson'] as String
          : null,
    ),
    isUndated: payload['isUndated'] == true,
    boardStatus: eventBoardStatusFromStorage(payload['boardStatus'] as String?),
    boardSortIndex: payload['boardSortIndex'] as int? ?? 0,
    authorId:
        _nonEmptyString(payload['authorId']) ??
        _nonEmptyString(record.authorId),
    authorDisplayName: _nonEmptyString(payload['authorName']),
    contextProfileId: record.spaceId,
    explicitEntrySource: CalendarEntrySourceX.fromStorage(
      payload['entrySource'] as String?,
    ),
  );
}

List<DateTime> _recurrenceExclusionsFromPayload(Map<String, dynamic> payload) {
  final raw = payload['recurrenceExclusions'];
  if (raw is! List) return const [];
  return raw
      .whereType<num>()
      .map((value) => DateTime.fromMillisecondsSinceEpoch(value.toInt()))
      .map(AppEvent.recurrenceDayKey)
      .toList();
}

String? _nonEmptyString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
