import 'package:flutter/widgets.dart';

import '../data/profiles/context_profile.dart';
import 'space_types.dart';

const freeSpaceMemberCap = 3;

enum CloudFeature {
  createFamily,
  joinByLink,
  createBooking,
  acceptBooking,
  createGroupPlan,
  voteGroupPlan,
  bookSlot,
  uploadPhoto,
  extraSpace,
  widerHistory,
  usePush,
}

class SpaceSubscriptionNeeded implements Exception {
  const SpaceSubscriptionNeeded();

  @override
  String toString() => 'subscription required';
}

bool isSpaceSubscriptionError(Object error) => error is SpaceSubscriptionNeeded;

/// Единственная матрица облачных прав. [subscribed] для join — флаг
/// пространства `rosterOpen` (владелец оплатил), не Play гостя.
bool canUseCloudFeature(
  CloudFeature feature, {
  bool remoteReady = true,
  bool subscribed = false,
  int ownedSharedCount = 0,
  int memberCount = 0,
  bool bookingOpen = false,
}) {
  switch (feature) {
    case CloudFeature.joinByLink:
      if (!remoteReady) return false;
      if (subscribed) return true;
      return memberCount < freeSpaceMemberCap;
    case CloudFeature.createFamily:
    case CloudFeature.createBooking:
      if (!remoteReady) return false;
      return subscribed || ownedSharedCount < 1;
    case CloudFeature.extraSpace:
      return remoteReady && subscribed;
    case CloudFeature.acceptBooking:
    case CloudFeature.createGroupPlan:
      return remoteReady;
    case CloudFeature.uploadPhoto:
    case CloudFeature.widerHistory:
    case CloudFeature.usePush:
      return subscribed;
    case CloudFeature.bookSlot:
      return bookingOpen;
    case CloudFeature.voteGroupPlan:
      return remoteReady;
  }
}

int ownedSharedCountOf(Iterable<ContextProfile> profiles) {
  var count = 0;
  for (final profile in profiles) {
    if (profile.kind == ProfileKind.personal) continue;
    if (profile.role != ProfileRole.owner) continue;
    count++;
  }
  return count;
}

void ensureCanJoinSpace({
  required SpaceRecord space,
  required List<SpaceMember> members,
  required String? uid,
}) {
  if (uid != null && members.any((member) => member.id == uid)) return;
  if (canUseCloudFeature(
    CloudFeature.joinByLink,
    subscribed: space.rosterOpen,
    memberCount: members.length,
  )) {
    return;
  }
  throw const SpaceSubscriptionNeeded();
}

void ensureCanBookSlot(SpaceRecord space) {
  if (canUseCloudFeature(
    CloudFeature.bookSlot,
    bookingOpen: space.bookingOpen,
  )) {
    return;
  }
  throw const SpaceSubscriptionNeeded();
}

bool isSpaceOwner(SpaceRecord space, String? uid) =>
    uid != null && uid.isNotEmpty && uid == space.ownerId;

/// Владелец, который уже выложил слоты, не должен упираться в «Запись закрыта».
Future<SpaceRecord> ensureBookingOpenForOwner({
  required SpaceRecord space,
  required String? uid,
  required Future<void> Function() open,
}) async {
  if (space.bookingOpen) return space;
  if (isSpaceOwner(space, uid)) {
    await open();
    return space.copyWith(bookingOpen: true);
  }
  ensureCanBookSlot(space);
  return space;
}

/// Старые семейные календари держали `bookingOpen: false` даже после услуг.
Future<void> repairOwnerPublishedBooking({
  required SpaceRecord? space,
  required String? uid,
  required Future<List<SpaceService>> Function() services,
  required Future<void> Function() open,
}) async {
  if (space == null || space.bookingOpen) return;
  if (!isSpaceOwner(space, uid)) return;
  if ((await services()).isEmpty) return;
  await open();
}

/// Generic [SpaceCloud.upsertEvent] / [SpaceCloud.deleteEvent], not book/cancel.
bool canMutateSpaceEvents({
  required SpaceRecord? space,
  required String? uid,
  List<SpaceMember> members = const [],
}) {
  if (space == null) return false;
  if (uid == null || uid.isEmpty) return false;
  if (uid == space.ownerId) return true;
  if (space.kind != ProfileKind.collaborative) return false;
  if (space.membersViewOnly) return false;
  return members.any((member) => member.id == uid);
}

bool shouldWatchCloudCalendar({
  required bool remoteReady,
  required AppLifecycleState lifecycle,
  required ProfileKind? activeKind,
}) {
  if (!remoteReady) return false;
  if (lifecycle != AppLifecycleState.resumed) return false;
  return activeKind == ProfileKind.collaborative ||
      activeKind == ProfileKind.booking;
}

bool shouldWatchEventLocks({
  required bool remoteReady,
  required AppLifecycleState lifecycle,
  required Iterable<ProfileKind> profileKinds,
}) {
  if (!remoteReady) return false;
  if (lifecycle != AppLifecycleState.resumed) return false;
  for (final kind in profileKinds) {
    if (kind == ProfileKind.collaborative || kind == ProfileKind.booking) {
      return true;
    }
  }
  return false;
}

int spaceSyncMonths({required bool subscribed}) => subscribed ? 12 : 2;

/// Upgrade flags on every platform. Demote only on Android (Play/debug source).
bool shouldWriteOwnedSpaceFlags({
  required bool subscribed,
  required TargetPlatform platform,
}) {
  if (subscribed) return true;
  return platform == TargetPlatform.android;
}
