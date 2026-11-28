import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/data/local/local_data_codec.dart';
import 'package:almanac/data/profiles/context_profile.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/inbox/inbox_attention.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AppEvent _event({
  required String id,
  String? authorId,
  bool isUndated = false,
}) {
  return AppEvent(
    id: id,
    dateTimeRange: DateTimeRange(
      start: DateTime(2026, 11, 22, 18),
      end: DateTime(2026, 11, 22, 19),
    ),
    title: id,
    startTime: '18:00',
    endTime: '19:00',
    color: Colors.teal,
    authorId: authorId,
    isUndated: isUndated,
  );
}

void main() {
  test('personal inbox is unscheduled only', () {
    expect(
      inboxTabsFor(
        const ProfileAccess(ProfileKind.personal, ProfileRole.owner),
      ),
      [InboxSheetTab.undated],
    );
  });

  test('family inbox has incoming and unscheduled', () {
    expect(
      inboxTabsFor(
        const ProfileAccess(ProfileKind.collaborative, ProfileRole.member),
      ),
      [InboxSheetTab.incoming, InboxSheetTab.undated],
    );
  });

  test('booking owner inbox includes bookings tab', () {
    expect(
      inboxTabsFor(const ProfileAccess(ProfileKind.booking, ProfileRole.owner)),
      [InboxSheetTab.incoming, InboxSheetTab.undated, InboxSheetTab.booking],
    );
  });

  test('family owner inbox includes bookings tab', () {
    expect(
      inboxTabsFor(
        const ProfileAccess(ProfileKind.collaborative, ProfileRole.owner),
      ),
      [InboxSheetTab.incoming, InboxSheetTab.undated, InboxSheetTab.booking],
    );
  });

  test('booking member has no inbox tabs', () {
    expect(
      inboxTabsFor(
        const ProfileAccess(ProfileKind.booking, ProfileRole.member),
      ),
      isEmpty,
    );
  });

  test('incoming skips booking entries', () {
    const me = 'u-me';
    final booking = _event(
      id: 'book',
      authorId: 'client',
    ).copyWith(explicitEntrySource: CalendarEntrySource.booking);
    final incoming = inboxIncomingEvents(
      events: [
        booking,
        _event(id: 'fresh', authorId: 'u-mom'),
      ],
      currentUserId: me,
      seenIds: const {},
    );
    expect(incoming.map((event) => event.id), ['fresh']);
  });

  test('incoming skips empty author, self, undated and seen', () {
    const me = 'u-me';
    final events = [
      _event(id: 'mine', authorId: me),
      _event(id: 'anon'),
      _event(id: 'note', authorId: 'u-mom', isUndated: true),
      _event(id: 'seen', authorId: 'u-dad'),
      _event(id: 'fresh', authorId: 'u-mom'),
    ];
    final incoming = inboxIncomingEvents(
      events: events,
      currentUserId: me,
      seenIds: {'seen'},
    );
    expect(incoming.map((event) => event.id), ['fresh']);
  });

  test('local snapshot keeps author, undated, seen and bell maps', () {
    final snapshot = LocalDataSnapshot(
      profiles: const [ContextProfile(id: 'home', name: 'Семья')],
      activeProfileId: 'home',
      visibleProfileIds: {'home'},
      eventsByProfile: {
        'home': [_event(id: 'note', authorId: 'u-mom', isUndated: true)],
      },
      schedulesByProfile: const {},
      templatesByProfile: const {},
      requestsByProfile: const {},
      inboxSeenEventIds: const {'seen-1'},
      inboxLocalBellMinutes: const {'fresh': 20},
      defaultReminderMinutes: 15,
    );
    final restored = LocalDataSnapshot.fromJson(snapshot.toJson());
    final event = restored.eventsByProfile['home']!.single;
    expect(event.isUndated, isTrue);
    expect(event.authorId, 'u-mom');
    expect(restored.inboxSeenEventIds, {'seen-1'});
    expect(restored.inboxLocalBellMinutes, {'fresh': 20});
    expect(restored.defaultReminderMinutes, 15);
  });

  test('booking tab lists future confirmed only, soonest first', () {
    final now = DateTime(2026, 11, 22, 12);
    SpaceBookingRequest request({
      required String id,
      required SpaceRequestStatus status,
      required DateTime start,
    }) {
      return SpaceBookingRequest(
        id: id,
        spaceId: 'studio',
        serviceId: 's1',
        start: start,
        end: start.add(const Duration(hours: 1)),
        memberId: 'client',
        fields: const {'name': 'Клиент'},
        status: status,
      );
    }

    final upcoming = upcomingConfirmedBookings([
      request(
        id: 'pending',
        status: SpaceRequestStatus.pending,
        start: now.add(const Duration(hours: 1)),
      ),
      request(
        id: 'past',
        status: SpaceRequestStatus.confirmed,
        start: now.subtract(const Duration(hours: 2)),
      ),
      request(
        id: 'later',
        status: SpaceRequestStatus.confirmed,
        start: now.add(const Duration(hours: 3)),
      ),
      request(
        id: 'sooner',
        status: SpaceRequestStatus.confirmed,
        start: now.add(const Duration(hours: 1)),
      ),
    ], now: now);
    expect(upcoming.map((item) => item.id), ['sooner', 'later']);
  });
}
