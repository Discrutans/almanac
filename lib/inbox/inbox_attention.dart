import '../calendar/calendar_types.dart';
import '../cloud/space_types.dart';
import '../data/profiles/profile_kind.dart';

/// Вкладки ящика. Свайп только внутри ящика, не через [calendar_period_swipe].
enum InboxSheetTab { incoming, undated, booking }

/// Набор вкладок по типу профиля.
List<InboxSheetTab> inboxTabsFor(ProfileAccess access) {
  if (access.canBookOnly) return const [];
  if (access.isPersonal) return const [InboxSheetTab.undated];
  if (access.isOwner && access.usesServer) {
    return const [
      InboxSheetTab.incoming,
      InboxSheetTab.undated,
      InboxSheetTab.booking,
    ];
  }
  return const [InboxSheetTab.incoming, InboxSheetTab.undated];
}

bool isInboxIncomingEvent({
  required AppEvent event,
  required String? currentUserId,
  required Set<String> seenIds,
}) {
  final author = event.authorId?.trim() ?? '';
  if (author.isEmpty) return false;
  final me = currentUserId?.trim() ?? '';
  if (me.isEmpty) return false;
  if (author == me) return false;
  if (event.isUndated) return false;
  if (seenIds.contains(event.id)) return false;
  switch (event.entrySource) {
    case CalendarEntrySource.booking:
    case CalendarEntrySource.bookingOffer:
    case CalendarEntrySource.bookingPending:
    case CalendarEntrySource.bookingSlot:
      return false;
    case CalendarEntrySource.personal:
    case CalendarEntrySource.scheduleGenerated:
    case CalendarEntrySource.scheduleOverride:
    case CalendarEntrySource.savingsGoalProjected:
    case CalendarEntrySource.guestCalendar:
      break;
  }
  return true;
}

List<AppEvent> inboxIncomingEvents({
  required Iterable<AppEvent> events,
  required String? currentUserId,
  required Set<String> seenIds,
}) {
  final incoming = events
      .where(
        (event) => isInboxIncomingEvent(
          event: event,
          currentUserId: currentUserId,
          seenIds: seenIds,
        ),
      )
      .toList();
  incoming.sort((a, b) => b.start.compareTo(a.start));
  return incoming;
}

List<SpaceBookingRequest> upcomingConfirmedBookings(
  Iterable<SpaceBookingRequest> requests, {
  required DateTime now,
}) {
  final upcoming = requests
      .where((request) => request.status == SpaceRequestStatus.confirmed)
      .where((request) => !request.end.isBefore(now))
      .toList();
  upcoming.sort((a, b) => a.start.compareTo(b.start));
  return upcoming;
}
