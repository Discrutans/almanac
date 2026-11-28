import '../data/profiles/profile_kind.dart';
import '../data/remote/event_lock.dart';
import '../platform/group_plan_types.dart';
import 'space_types.dart';

abstract interface class SpaceCloud {
  bool get isConfigured;

  String? get currentUserId;

  Future<void> signInOwner();

  Future<void> signInSubscriber();

  Future<void> signOut();

  /// Removes this uid from [spaceIds], billing, and Auth. Local calendars stay.
  Future<void> deleteCloudAccount({Iterable<String> spaceIds = const []});

  Future<SpaceRecord> createSpace({
    required String name,
    required ProfileKind kind,
    List<SpaceJoinField> joinFields = const [],
    String ownerName = '',
  });

  Future<SpaceRecord> joinSpace({
    required String inviteCode,
    required Map<String, String> fields,
  });

  /// Owner only. Invite and memberships go with it.
  Future<void> deleteSpace(String spaceId);

  /// Owner may remove a member. The owner row cannot be removed this way.
  Future<void> removeMember({required String spaceId, required String memberId});

  Future<SpaceRecord?> spaceById(String spaceId);

  Future<SpaceRecord?> spaceByInviteCode(String code);

  Future<List<SpaceMember>> members(String spaceId);

  Future<void> setJoinFields(String spaceId, List<SpaceJoinField> fields);

  Future<void> setSpaceFlags(
    String spaceId, {
    bool? bookingOpen,
    bool? rosterOpen,
    bool? membersViewOnly,
  });

  /// Cloud copy of owner Play/debug. Same Google uid on every device.
  Future<bool> ownerBillingSubscribed();

  Future<void> setOwnerBilling({required bool subscribed});

  Future<void> upsertEvent(SpaceEventRecord event);

  Future<void> deleteEvent({required String spaceId, required String eventId});

  Future<List<SpaceEventRecord>> eventsInWindow({
    required String spaceId,
    required DateTime start,
    required DateTime end,
  });

  Future<void> setServices(String spaceId, List<SpaceService> services);

  Future<List<SpaceService>> services(String spaceId);

  Future<void> setWorkWindows(String spaceId, List<SpaceWorkWindow> windows);

  Future<List<SpaceWorkWindow>> workWindows(String spaceId);

  Future<SpaceBookingRequest> bookSlot({
    required String spaceId,
    required String serviceId,
    required DateTime start,
    required DateTime end,
    required Map<String, String> fields,
  });

  Future<List<SpaceBookingRequest>> requests(String spaceId);

  Future<void> decideRequest({
    required String spaceId,
    required String requestId,
    required SpaceRequestStatus status,
  });

  Future<void> cancelBooking({
    required String spaceId,
    required String requestId,
  });

  Future<void> rescheduleBooking({
    required String spaceId,
    required String requestId,
    required DateTime start,
    required DateTime end,
  });

  Future<void> registerPushToken(
    String token, {
    Iterable<String> spaceIds = const [],
  });

  List<SpacePush> get pushLog;

  bool get quotaExceeded;

  /// Снимок пространства (события/заявки/услуги). Memory — пустой поток.
  Stream<void> watchSpace(String spaceId);

  Future<RemoteEventLock?> acquireEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
    Duration ttl = eventLockTtl,
  });

  Future<void> releaseEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
  });

  Future<List<RemoteEventLock>> listEventLocks(String spaceId);

  /// Смена локов без событий. Не смешивать с [watchSpace] (иначе pull).
  Stream<void> watchEventLocks(String spaceId);

  Future<GroupPlan> createGroupPlan({
    required String spaceId,
    required String title,
    required List<PlanSlot> slots,
  });

  Future<GroupPlan?> getPlanByToken(String token);

  Future<GroupPlan> castVote({
    required String token,
    required String participantName,
    required List<String> slotIds,
  });
}

Map<String, String> validateJoinFields({
  required List<SpaceJoinField> schema,
  required Map<String, String> fields,
}) {
  final filled = <String, String>{};
  for (final field in schema) {
    final value = fields[field.id]?.trim() ?? '';
    if (field.required && value.isEmpty) {
      throw ArgumentError('required:${field.id}');
    }
    filled[field.id] = value;
  }
  return filled;
}
