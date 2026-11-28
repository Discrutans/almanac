import '../calendar/calendar_types.dart';
import 'space_types.dart';

AppEvent stampSpaceAuthor({
  required AppEvent event,
  required String? uid,
  required Iterable<SpaceMember> members,
}) {
  final id = uid?.trim() ?? '';
  if (id.isEmpty) return event;
  final name = spaceAuthorDisplayName(uid: id, members: members);
  return event.copyWith(
    authorId: event.authorId ?? id,
    authorDisplayName: event.authorDisplayName ?? name,
  );
}

AppEvent keepLocalAuthorName({
  required AppEvent remote,
  required AppEvent local,
}) {
  final remoteName = remote.authorDisplayName?.trim();
  if (remoteName != null && remoteName.isNotEmpty) return remote;
  final localName = local.authorDisplayName?.trim();
  if (localName == null || localName.isEmpty) return remote;
  return remote.copyWith(authorDisplayName: localName);
}

AppEvent mergePulledSpaceEvent({
  required AppEvent remote,
  required AppEvent local,
  bool remoteHasBoardFields = true,
  Map<String, dynamic>? payload,
}) {
  var merged = keepLocalAuthorName(remote: remote, local: local);
  if (merged.checklist.isEmpty && local.checklist.isNotEmpty) {
    merged = merged.copyWith(checklist: local.checklist);
  }
  final hasBoard = payload == null
      ? remoteHasBoardFields
      : payload.containsKey('boardStatus') ||
            payload.containsKey('boardSortIndex');
  if (!hasBoard) {
    merged = merged.copyWith(
      boardStatus: local.boardStatus,
      boardSortIndex: local.boardSortIndex,
    );
  }
  if (payload != null) {
    if (!_payloadHasAny(payload, const [
      'rrule',
      'recurrenceUntil',
      'seriesId',
      'parentEventId',
      'recurrenceExclusions',
    ])) {
      merged = merged.copyWith(
        rrule: local.rrule,
        recurrenceUntil: local.recurrenceUntil,
        seriesId: local.seriesId,
        parentEventId: local.parentEventId,
        recurrenceExclusions: local.recurrenceExclusions,
      );
    }
    if (!_payloadHasAny(payload, const ['incomeAmount', 'isGift'])) {
      merged = merged.copyWith(
        incomeAmount: local.incomeAmount,
        isGift: local.isGift,
      );
    }
    if (!_payloadHasAny(payload, const [
      'overtimeMinutes',
      'shiftSkipped',
      'unpaidMinutes',
    ])) {
      merged = merged.copyWith(
        overtimeMinutes: local.overtimeMinutes,
        shiftSkipped: local.shiftSkipped,
        unpaidMinutes: local.unpaidMinutes,
      );
    }
    if (!payload.containsKey('attachmentsJson') &&
        local.attachments.isNotEmpty) {
      merged = merged.copyWith(attachments: local.attachments);
    }
    if (!payload.containsKey('extraIntervals')) {
      merged = merged.copyWith(extraIntervals: local.extraIntervals);
    }
    if (!payload.containsKey('notes') && local.notes != null) {
      merged = merged.copyWith(notes: local.notes);
    }
    if (!payload.containsKey('reminderMinutesBefore') &&
        local.reminderMinutesBefore != null) {
      merged = merged.copyWith(
        reminderMinutesBefore: local.reminderMinutesBefore,
      );
    }
    if (!_payloadHasAny(payload, const [
      'pomodoroEnabled',
      'pomodoroWorkMinutes',
      'pomodoroBreakMinutes',
      'pomodoroCompletedSessions',
      'pomodoroRemainingSeconds',
      'pomodoroOnBreak',
      'pomodoroWorkRemainingSeconds',
      'pomodoroBreakRemainingSeconds',
    ])) {
      merged = merged.copyWith(
        pomodoroEnabled: local.pomodoroEnabled,
        pomodoroWorkMinutes: local.pomodoroWorkMinutes,
        pomodoroBreakMinutes: local.pomodoroBreakMinutes,
        pomodoroCompletedSessions: local.pomodoroCompletedSessions,
        pomodoroRemainingSeconds: local.pomodoroRemainingSeconds,
        pomodoroOnBreak: local.pomodoroOnBreak,
        pomodoroWorkRemainingSeconds: local.pomodoroWorkRemainingSeconds,
        pomodoroBreakRemainingSeconds: local.pomodoroBreakRemainingSeconds,
      );
    }
    if (!payload.containsKey('kind')) {
      merged = merged.copyWith(kind: local.kind);
    }
    if (!payload.containsKey('colorValue')) {
      merged = merged.copyWith(color: local.color);
    }
  }
  return merged;
}

bool _payloadHasAny(Map<String, dynamic> payload, List<String> keys) {
  for (final key in keys) {
    if (payload.containsKey(key)) return true;
  }
  return false;
}
