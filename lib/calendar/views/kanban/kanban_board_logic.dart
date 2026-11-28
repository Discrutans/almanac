import '../../calendar_entry_capabilities.dart';
import '../../calendar_types.dart';

bool kanbanEventCanDrag(
  AppEvent event, {
  Set<String> lockedByOtherEventIds = const {},
}) {
  if (lockedByOtherEventIds.contains(event.id)) return false;
  return event.capabilities.canDragInWeekView;
}

List<AppEvent> kanbanEventsOnDate(List<AppEvent> events, DateTime date) {
  final dayEvents = [
    for (final event in events)
      if (event.isOnDate(date) && !event.isFromWorkSchedule) event,
  ];
  return dayEvents;
}

List<AppEvent> kanbanColumnEvents(
  List<AppEvent> dayEvents,
  EventBoardStatus status,
) {
  return [
    for (final event in dayEvents)
      if (event.boardStatus == status) event,
  ]..sort((a, b) {
    final byIndex = a.boardSortIndex.compareTo(b.boardSortIndex);
    if (byIndex != 0) return byIndex;
    return a.start.compareTo(b.start);
  });
}

/// Events whose [boardStatus] / [boardSortIndex] changed after a drop.
List<AppEvent> kanbanMovedEvents({
  required List<AppEvent> dayEvents,
  required String eventId,
  required EventBoardStatus toStatus,
  required int toIndex,
  Set<String> lockedByOtherEventIds = const {},
}) {
  AppEvent? moving;
  for (final event in dayEvents) {
    if (event.id == eventId) {
      moving = event;
      break;
    }
  }
  if (moving == null ||
      !kanbanEventCanDrag(
        moving,
        lockedByOtherEventIds: lockedByOtherEventIds,
      )) {
    return const [];
  }

  final fromStatus = moving.boardStatus;
  final source = kanbanColumnEvents(dayEvents, fromStatus)
    ..removeWhere((event) => event.id == eventId);
  final dest = fromStatus == toStatus
      ? source
      : List<AppEvent>.from(kanbanColumnEvents(dayEvents, toStatus));

  final insertAt = toIndex.clamp(0, dest.length);
  dest.insert(insertAt, moving);

  final changed = <AppEvent>[];
  void reindex(List<AppEvent> column, EventBoardStatus status) {
    for (var i = 0; i < column.length; i++) {
      final event = column[i];
      if (event.boardStatus == status && event.boardSortIndex == i) continue;
      changed.add(event.copyWith(boardStatus: status, boardSortIndex: i));
    }
  }

  if (fromStatus == toStatus) {
    reindex(dest, toStatus);
  } else {
    reindex(source, fromStatus);
    reindex(dest, toStatus);
  }
  return changed;
}
