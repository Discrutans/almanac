import 'package:almanac/cloud/cloud_features.dart';
import 'package:almanac/cloud/space_invite.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/data/profiles/context_profile.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('personal calendar needs no subscription', () {
    expect(
      canUseCloudFeature(CloudFeature.createFamily, remoteReady: false),
      isFalse,
    );
  });

  test('one shared space is free, a second needs a subscription', () {
    expect(
      canUseCloudFeature(CloudFeature.createFamily, ownedSharedCount: 0),
      isTrue,
    );
    expect(
      canUseCloudFeature(CloudFeature.createFamily, ownedSharedCount: 1),
      isFalse,
    );
    expect(
      canUseCloudFeature(
        CloudFeature.createFamily,
        ownedSharedCount: 1,
        subscribed: true,
      ),
      isTrue,
    );
  });

  test('booking and group-plan are free on Spark', () {
    expect(canUseCloudFeature(CloudFeature.createBooking), isTrue);
    expect(canUseCloudFeature(CloudFeature.createGroupPlan), isTrue);
    expect(canUseCloudFeature(CloudFeature.acceptBooking), isTrue);
    expect(
      canUseCloudFeature(CloudFeature.createBooking, remoteReady: false),
      isFalse,
    );
    expect(
      canUseCloudFeature(CloudFeature.createGroupPlan, remoteReady: false),
      isFalse,
    );
    expect(
      canUseCloudFeature(CloudFeature.acceptBooking, remoteReady: false),
      isFalse,
    );
    expect(
      canUseCloudFeature(CloudFeature.createBooking, ownedSharedCount: 1),
      isFalse,
    );
    expect(
      canUseCloudFeature(
        CloudFeature.createBooking,
        ownedSharedCount: 1,
        subscribed: true,
      ),
      isTrue,
    );
  });

  test('guest book looks at bookingOpen, not Play', () {
    expect(canUseCloudFeature(CloudFeature.bookSlot), isFalse);
    expect(
      canUseCloudFeature(CloudFeature.bookSlot, bookingOpen: true),
      isTrue,
    );
  });

  test('owner can open a closed booking space', () async {
    const space = SpaceRecord(
      id: 's',
      ownerId: 'owner',
      name: 'Студия',
      kind: ProfileKind.booking,
      inviteCode: 'code',
    );
    var opened = false;
    final ready = await ensureBookingOpenForOwner(
      space: space,
      uid: 'owner',
      open: () async {
        opened = true;
      },
    );
    expect(opened, isTrue);
    expect(ready.bookingOpen, isTrue);

    await expectLater(
      ensureBookingOpenForOwner(space: space, uid: 'guest', open: () async {}),
      throwsA(isA<SpaceSubscriptionNeeded>()),
    );
  });

  test('owner with services repairs a closed family space', () async {
    const space = SpaceRecord(
      id: 'home',
      ownerId: 'owner',
      name: 'Дом',
      kind: ProfileKind.collaborative,
      inviteCode: 'code',
    );
    var opened = false;
    await repairOwnerPublishedBooking(
      space: space,
      uid: 'owner',
      services: () async => const [
        SpaceService(id: 's1', title: 'Игры', durationMinutes: 60),
      ],
      open: () async {
        opened = true;
      },
    );
    expect(opened, isTrue);

    opened = false;
    await repairOwnerPublishedBooking(
      space: space,
      uid: 'guest',
      services: () async => const [
        SpaceService(id: 's1', title: 'Игры', durationMinutes: 60),
      ],
      open: () async {
        opened = true;
      },
    );
    expect(opened, isFalse);

    opened = false;
    await repairOwnerPublishedBooking(
      space: space,
      uid: 'owner',
      services: () async => const [],
      open: () async {
        opened = true;
      },
    );
    expect(opened, isFalse);
  });

  test('join cap is three unless the owner paid', () {
    expect(canUseCloudFeature(CloudFeature.joinByLink, memberCount: 2), isTrue);
    expect(
      canUseCloudFeature(CloudFeature.joinByLink, memberCount: 3),
      isFalse,
    );
    expect(
      canUseCloudFeature(
        CloudFeature.joinByLink,
        memberCount: 3,
        subscribed: true,
      ),
      isTrue,
    );
  });

  test('vote by token does not consume a member slot', () {
    expect(
      canUseCloudFeature(CloudFeature.voteGroupPlan, memberCount: 3),
      isTrue,
    );
  });

  test('ownedSharedCount ignores joined calendars', () {
    const profiles = [
      ContextProfile(id: 'p', name: 'Me'),
      ContextProfile(id: 'a', name: 'Mine', kind: ProfileKind.collaborative),
      ContextProfile(
        id: 'b',
        name: 'Theirs',
        kind: ProfileKind.collaborative,
        role: ProfileRole.member,
      ),
    ];
    expect(ownedSharedCountOf(profiles), 1);
  });

  test('REST watch policy follows resume and the active shared profile', () {
    expect(
      shouldWatchCloudCalendar(
        remoteReady: true,
        lifecycle: AppLifecycleState.resumed,
        activeKind: ProfileKind.collaborative,
      ),
      isTrue,
    );
    expect(
      shouldWatchCloudCalendar(
        remoteReady: true,
        lifecycle: AppLifecycleState.paused,
        activeKind: ProfileKind.collaborative,
      ),
      isFalse,
    );
    expect(
      shouldWatchCloudCalendar(
        remoteReady: true,
        lifecycle: AppLifecycleState.resumed,
        activeKind: ProfileKind.personal,
      ),
      isFalse,
    );
    expect(
      shouldWatchCloudCalendar(
        remoteReady: false,
        lifecycle: AppLifecycleState.resumed,
        activeKind: ProfileKind.collaborative,
      ),
      isFalse,
    );
  });

  test(
    'event lock watch follows any shared profile, even if active is personal',
    () {
      expect(
        shouldWatchEventLocks(
          remoteReady: true,
          lifecycle: AppLifecycleState.resumed,
          profileKinds: const [ProfileKind.personal, ProfileKind.collaborative],
        ),
        isTrue,
      );
      expect(
        shouldWatchEventLocks(
          remoteReady: true,
          lifecycle: AppLifecycleState.resumed,
          profileKinds: const [ProfileKind.personal],
        ),
        isFalse,
      );
      expect(
        shouldWatchEventLocks(
          remoteReady: true,
          lifecycle: AppLifecycleState.paused,
          profileKinds: const [ProfileKind.collaborative],
        ),
        isFalse,
      );
    },
  );

  test('paid owner syncs twelve months, free owner two', () {
    expect(spaceSyncMonths(subscribed: true), 12);
    expect(spaceSyncMonths(subscribed: false), 2);
  });

  test('Windows does not demote owned space flags', () {
    expect(
      shouldWriteOwnedSpaceFlags(
        subscribed: true,
        platform: TargetPlatform.windows,
      ),
      isTrue,
    );
    expect(
      shouldWriteOwnedSpaceFlags(
        subscribed: false,
        platform: TargetPlatform.windows,
      ),
      isFalse,
    );
    expect(
      shouldWriteOwnedSpaceFlags(
        subscribed: false,
        platform: TargetPlatform.android,
      ),
      isTrue,
    );
  });

  test('event mutation follows owner, family edit, and booking-only', () {
    const family = SpaceRecord(
      id: 's',
      ownerId: 'owner',
      name: 'Дом',
      kind: ProfileKind.collaborative,
      inviteCode: 'code',
    );
    const member = SpaceMember(
      id: 'kid',
      spaceId: 's',
      role: ProfileRole.member,
      fields: {'name': 'Сын'},
    );
    expect(
      canMutateSpaceEvents(space: family, uid: 'kid', members: [member]),
      isTrue,
    );
    expect(
      canMutateSpaceEvents(space: family, uid: 'kid', members: const []),
      isFalse,
    );
    const locked = SpaceRecord(
      id: 's',
      ownerId: 'owner',
      name: 'Дом',
      kind: ProfileKind.collaborative,
      inviteCode: 'code',
      membersViewOnly: true,
    );
    expect(
      canMutateSpaceEvents(space: locked, uid: 'kid', members: [member]),
      isFalse,
    );
    expect(
      canMutateSpaceEvents(space: locked, uid: 'owner', members: [member]),
      isTrue,
    );
    const salon = SpaceRecord(
      id: 'b',
      ownerId: 'owner',
      name: 'Салон',
      kind: ProfileKind.booking,
      inviteCode: 'code',
      bookingOpen: true,
    );
    expect(
      canMutateSpaceEvents(space: salon, uid: 'kid', members: [member]),
      isFalse,
    );
    expect(
      canMutateSpaceEvents(space: salon, uid: 'owner', members: [member]),
      isTrue,
    );
  });

  test('/book token is a space invite, /plan is a poll token', () {
    final book = parseBookSpaceInvite(
      Uri.parse('https://calendar.example.com/book/home12abcd'),
    );
    expect(book?.code, 'home12abcd');
    expect(book?.kind, ProfileKind.booking);
    expect(
      parseGroupPlanToken(Uri.parse('almanac://plan/vote12abcd')),
      'vote12abcd',
    );
    expect(
      parseGroupPlanToken(Uri.parse('https://x.example/plan/vote12abcd')),
      'vote12abcd',
    );
    expect(
      parseSpaceInvite(Uri.parse('https://x.example/book/home12abcd')),
      isNull,
    );
  });
}
