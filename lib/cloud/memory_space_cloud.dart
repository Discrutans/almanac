import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../calendar/calendar_types.dart';
import '../data/profiles/profile_kind.dart';
import '../data/remote/event_lock.dart';
import '../platform/group_plan_types.dart';
import 'cloud_features.dart';
import 'space_booking_slots.dart';
import 'space_cloud.dart';
import 'space_quota.dart';
import 'space_sync_window.dart';
import 'space_types.dart';

const _uuid = Uuid();

class MemorySpaceCloud implements SpaceCloud {
  MemorySpaceCloud({this.maxWrites, this.onChanged, this.now});

  /// Для тестов Spark: после N записей — [SpaceQuotaExceeded].
  final int? maxWrites;
  void Function()? onChanged;
  DateTime Function()? now;

  String? _uid;
  var _writes = 0;
  var _quotaExceeded = false;
  var _restoring = false;
  final _spaces = <String, SpaceRecord>{};
  final _members = <String, List<SpaceMember>>{};
  final _events = <String, List<SpaceEventRecord>>{};
  final _services = <String, List<SpaceService>>{};
  final _windows = <String, List<SpaceWorkWindow>>{};
  final _requests = <String, List<SpaceBookingRequest>>{};
  final _plans = <String, GroupPlan>{};
  final _planByToken = <String, String>{};
  final _eventLocks = <String, Map<String, RemoteEventLock>>{};
  final _lockWatchers = <String, StreamController<void>>{};
  final _push = <SpacePush>[];
  final _ownerBilling = <String, bool>{};
  String? _pushToken;

  @override
  bool get isConfigured => true;

  @override
  String? get currentUserId => _uid;

  @override
  bool get quotaExceeded => _quotaExceeded;

  @override
  List<SpacePush> get pushLog => List.unmodifiable(_push);

  void _touchWrite() {
    _writes++;
    if (maxWrites != null && _writes > maxWrites!) {
      _quotaExceeded = true;
      throw const SpaceQuotaExceeded();
    }
    _notify();
  }

  void _notify() {
    if (_restoring) return;
    onChanged?.call();
  }

  @override
  Future<void> signInOwner() async {
    _uid ??= 'local-owner';
  }

  @override
  Future<void> signInSubscriber() async {
    _uid ??= 'local-member';
  }

  @override
  Future<void> signOut() async {
    _uid = null;
  }

  @override
  Future<void> deleteCloudAccount({
    Iterable<String> spaceIds = const [],
  }) async {
    final uid = _uid;
    if (uid == null) return;
    final ids = spaceIds.isEmpty ? _spaces.keys.toList() : spaceIds.toList();
    for (final spaceId in ids) {
      final space = _spaces[spaceId];
      if (space == null) continue;
      if (space.ownerId == uid) {
        _purgeOwnedSpace(spaceId);
      } else {
        final members = [...?_members[spaceId]];
        members.removeWhere((member) => member.id == uid);
        _members[spaceId] = members;
      }
    }
    _ownerBilling.remove(uid);
    _uid = null;
    _notify();
  }

  void _purgeOwnedSpace(String spaceId) {
    _spaces.remove(spaceId);
    _members.remove(spaceId);
    _events.remove(spaceId);
    _services.remove(spaceId);
    _windows.remove(spaceId);
    _requests.remove(spaceId);
    _eventLocks.remove(spaceId);
    final planIds = [
      for (final entry in _plans.entries)
        if (entry.value.profileId == spaceId) entry.key,
    ];
    for (final id in planIds) {
      final plan = _plans.remove(id);
      if (plan != null) _planByToken.remove(plan.token);
    }
  }

  /// Тесты: второй человек на том же in-memory облаке.
  void becomeNewUser() {
    _uid = 'member-${_uuid.v4()}';
  }

  void becomeUser(String id) {
    _uid = id;
  }

  @override
  Future<SpaceRecord> createSpace({
    required String name,
    required ProfileKind kind,
    List<SpaceJoinField> joinFields = const [],
    String ownerName = '',
  }) async {
    await signInOwner();
    _touchWrite();
    final id = _uuid.v4();
    final fields = normalizeSpaceJoinFields(joinFields);
    final space = SpaceRecord(
      id: id,
      ownerId: _uid!,
      name: name.trim().isEmpty ? 'Almanac' : name.trim(),
      kind: kind,
      inviteCode: _uuid.v4().replaceAll('-', '').substring(0, 10),
      joinFields: fields,
      bookingOpen: kind == ProfileKind.booking,
    );
    _spaces[id] = space;
    _members[id] = [
      SpaceMember(
        id: _uid!,
        spaceId: id,
        role: ProfileRole.owner,
        fields: ownerMemberFields(ownerName),
        fcmToken: _pushToken,
      ),
    ];
    _events[id] = [];
    _services[id] = [];
    _windows[id] = [];
    _requests[id] = [];
    return space;
  }

  @override
  Future<SpaceRecord> joinSpace({
    required String inviteCode,
    required Map<String, String> fields,
  }) async {
    await signInSubscriber();
    final space = await spaceByInviteCode(inviteCode);
    if (space == null) {
      throw StateError('space not found');
    }
    final filled = validateJoinFields(schema: space.joinFields, fields: fields);
    final existing = _members[space.id] ?? [];
    ensureCanJoinSpace(space: space, members: existing, uid: _uid);
    if (existing.any((member) => member.id == _uid)) {
      return space;
    }
    _touchWrite();
    _members[space.id] = [
      ...existing,
      SpaceMember(
        id: _uid!,
        spaceId: space.id,
        role: ProfileRole.member,
        fields: filled,
        fcmToken: _pushToken,
      ),
    ];
    return space;
  }

  @override
  Future<void> deleteSpace(String spaceId) async {
    final uid = _uid;
    final space = _spaces[spaceId];
    if (space == null) return;
    if (uid == null || space.ownerId != uid) {
      throw StateError('owner required');
    }
    _purgeOwnedSpace(spaceId);
    _notify();
  }

  @override
  Future<void> removeMember({
    required String spaceId,
    required String memberId,
  }) async {
    final space = _spaces[spaceId];
    if (space == null) return;
    if (space.ownerId == memberId) {
      throw StateError('owner required');
    }
    final uid = _uid;
    if (uid != space.ownerId && uid != memberId) {
      throw StateError('owner required');
    }
    final members = [...?_members[spaceId]];
    members.removeWhere((member) => member.id == memberId);
    _members[spaceId] = members;
    _notify();
  }

  @override
  Future<SpaceRecord?> spaceById(String spaceId) async => _spaces[spaceId];

  @override
  Future<SpaceRecord?> spaceByInviteCode(String code) async {
    final needle = code.trim();
    for (final space in _spaces.values) {
      if (space.inviteCode == needle) return space;
    }
    return null;
  }

  @override
  Future<List<SpaceMember>> members(String spaceId) async {
    return List.unmodifiable(_members[spaceId] ?? const []);
  }

  @override
  Future<void> setJoinFields(
    String spaceId,
    List<SpaceJoinField> fields,
  ) async {
    final space = _spaces[spaceId];
    if (space == null) return;
    _touchWrite();
    _spaces[spaceId] = space.copyWith(
      joinFields: normalizeSpaceJoinFields(fields),
    );
  }

  @override
  Future<void> setSpaceFlags(
    String spaceId, {
    bool? bookingOpen,
    bool? rosterOpen,
    bool? membersViewOnly,
  }) async {
    final space = _spaces[spaceId];
    if (space == null) return;
    _spaces[spaceId] = space.copyWith(
      bookingOpen: bookingOpen,
      rosterOpen: rosterOpen,
      membersViewOnly: membersViewOnly,
    );
    _notify();
  }

  @override
  Future<bool> ownerBillingSubscribed() async {
    final uid = _uid;
    if (uid == null) return false;
    return _ownerBilling[uid] == true;
  }

  @override
  Future<void> setOwnerBilling({required bool subscribed}) async {
    final uid = _uid;
    if (uid == null) return;
    _ownerBilling[uid] = subscribed;
    _notify();
  }

  bool _canMutateSpaceEvents(String spaceId) {
    return canMutateSpaceEvents(
      space: _spaces[spaceId],
      uid: _uid,
      members: _members[spaceId] ?? const <SpaceMember>[],
    );
  }

  void _removeEventRecord(String spaceId, String eventId) {
    final list = [..._events[spaceId] ?? const <SpaceEventRecord>[]];
    list.removeWhere((item) => item.id == eventId);
    _events[spaceId] = list;
  }

  @override
  Future<void> upsertEvent(SpaceEventRecord event) async {
    if (!_canMutateSpaceEvents(event.spaceId)) {
      throw StateError('Space is view-only');
    }
    _touchWrite();
    final list = [..._events[event.spaceId] ?? const <SpaceEventRecord>[]];
    list.removeWhere((item) => item.id == event.id);
    list.add(event);
    _events[event.spaceId] = list;
    _push.add(
      SpacePush(
        spaceId: event.spaceId,
        title: event.title,
        body: event.title,
        eventId: event.id,
      ),
    );
  }

  @override
  Future<void> deleteEvent({
    required String spaceId,
    required String eventId,
  }) async {
    if (!_canMutateSpaceEvents(spaceId)) {
      throw StateError('Space is view-only');
    }
    _touchWrite();
    _removeEventRecord(spaceId, eventId);
  }

  @override
  Future<List<SpaceEventRecord>> eventsInWindow({
    required String spaceId,
    required DateTime start,
    required DateTime end,
  }) async {
    final window = DateTimeRange(start: start, end: end);
    return [
      for (final event in _events[spaceId] ?? const <SpaceEventRecord>[])
        if (eventOverlapsSyncWindow(
          start: event.start,
          end: event.end,
          window: window,
        ))
          event,
    ];
  }

  @override
  Future<void> setServices(String spaceId, List<SpaceService> services) async {
    _touchWrite();
    _services[spaceId] = List.of(services);
    if (services.isNotEmpty) {
      await setSpaceFlags(spaceId, bookingOpen: true);
    }
  }

  @override
  Future<List<SpaceService>> services(String spaceId) async {
    return List.unmodifiable(_services[spaceId] ?? const []);
  }

  SpaceService? _serviceById(String spaceId, String serviceId) {
    for (final service in _services[spaceId] ?? const <SpaceService>[]) {
      if (service.id == serviceId) return service;
    }
    final list = _services[spaceId];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  @override
  Future<void> setWorkWindows(
    String spaceId,
    List<SpaceWorkWindow> windows,
  ) async {
    _touchWrite();
    _windows[spaceId] = List.of(windows);
  }

  @override
  Future<List<SpaceWorkWindow>> workWindows(String spaceId) async {
    return List.unmodifiable(_windows[spaceId] ?? const []);
  }

  @override
  Future<SpaceBookingRequest> bookSlot({
    required String spaceId,
    required String serviceId,
    required DateTime start,
    required DateTime end,
    required Map<String, String> fields,
  }) async {
    await signInSubscriber();
    var space = _spaces[spaceId];
    if (space == null) throw StateError('space not found');
    space = await ensureBookingOpenForOwner(
      space: space,
      uid: _uid,
      open: () => setSpaceFlags(spaceId, bookingOpen: true),
    );
    final service = _serviceById(spaceId, serviceId);
    final open = _requests[spaceId] ?? const <SpaceBookingRequest>[];
    if (overlappingBookingCount(
          requests: open,
          start: start,
          end: end,
          serviceId: serviceId,
        ) >=
        bookingSlotCapacityOf(service)) {
      throw StateError('slot taken');
    }
    _touchWrite();
    final request = SpaceBookingRequest(
      id: _uuid.v4(),
      spaceId: spaceId,
      serviceId: serviceId,
      start: start,
      end: end,
      memberId: _uid!,
      fields: fields,
      status: SpaceRequestStatus.confirmed,
    );
    _requests[spaceId] = [...open, request];
    final bookingId = 'event-from-session-${request.id}';
    final list = [..._events[spaceId] ?? const <SpaceEventRecord>[]];
    list.removeWhere((item) => item.id == bookingId);
    list.add(
      SpaceEventRecord(
        id: bookingId,
        spaceId: spaceId,
        authorId: _uid!,
        start: start,
        end: end,
        title: memberDisplayName(fields),
        updatedAt: DateTime.now().toUtc(),
        payload: spaceBookingEventPayload(
          title: memberDisplayName(fields),
          requestId: request.id,
          fields: fields,
          schema: service?.formFields ?? const [],
        ),
      ),
    );
    _events[spaceId] = list;
    _push.add(
      SpacePush(
        spaceId: spaceId,
        title: memberDisplayName(fields),
        body: 'booking',
        eventId: bookingId,
      ),
    );
    return request;
  }

  @override
  Future<List<SpaceBookingRequest>> requests(String spaceId) async {
    return List.unmodifiable(_requests[spaceId] ?? const []);
  }

  @override
  Future<void> decideRequest({
    required String spaceId,
    required String requestId,
    required SpaceRequestStatus status,
  }) async {
    _touchWrite();
    final list = [..._requests[spaceId] ?? const <SpaceBookingRequest>[]];
    final index = list.indexWhere((item) => item.id == requestId);
    if (index < 0) return;
    final current = list[index];
    list[index] = SpaceBookingRequest(
      id: current.id,
      spaceId: current.spaceId,
      serviceId: current.serviceId,
      start: current.start,
      end: current.end,
      memberId: current.memberId,
      fields: current.fields,
      status: status,
    );
    _requests[spaceId] = list;
  }

  @override
  Future<void> cancelBooking({
    required String spaceId,
    required String requestId,
  }) async {
    await decideRequest(
      spaceId: spaceId,
      requestId: requestId,
      status: SpaceRequestStatus.rejected,
    );
    _removeEventRecord(spaceId, AppEvent.bookingEventId(requestId));
  }

  @override
  Future<void> rescheduleBooking({
    required String spaceId,
    required String requestId,
    required DateTime start,
    required DateTime end,
  }) async {
    final open = _requests[spaceId] ?? const <SpaceBookingRequest>[];
    final index = open.indexWhere((item) => item.id == requestId);
    if (index < 0) throw StateError('request not found');
    final current = open[index];
    final service = _serviceById(spaceId, current.serviceId);
    if (overlappingBookingCount(
          requests: open,
          start: start,
          end: end,
          exceptRequestId: requestId,
          serviceId: current.serviceId,
        ) >=
        bookingSlotCapacityOf(service)) {
      throw StateError('slot taken');
    }
    _touchWrite();
    final next = [...open];
    next[index] = SpaceBookingRequest(
      id: current.id,
      spaceId: current.spaceId,
      serviceId: current.serviceId,
      start: start,
      end: end,
      memberId: current.memberId,
      fields: current.fields,
      status: current.status,
    );
    _requests[spaceId] = next;
    final bookingId = AppEvent.bookingEventId(requestId);
    final list = [..._events[spaceId] ?? const <SpaceEventRecord>[]];
    final eventIndex = list.indexWhere((item) => item.id == bookingId);
    if (eventIndex >= 0) {
      final event = list[eventIndex];
      list[eventIndex] = SpaceEventRecord(
        id: event.id,
        spaceId: event.spaceId,
        authorId: event.authorId,
        start: start,
        end: end,
        title: event.title,
        updatedAt: DateTime.now().toUtc(),
        payload: {
          ...event.payload,
          'start': start.toUtc().toIso8601String(),
          'end': end.toUtc().toIso8601String(),
        },
      );
      _events[spaceId] = list;
    }
  }

  @override
  Future<void> registerPushToken(
    String token, {
    Iterable<String> spaceIds = const [],
  }) async {
    _pushToken = token;
    final uid = _uid;
    if (uid == null) return;
    for (final entry in [..._members.entries]) {
      if (spaceIds.isNotEmpty && !spaceIds.contains(entry.key)) continue;
      final list = [...entry.value];
      final index = list.indexWhere((member) => member.id == uid);
      if (index < 0) continue;
      final current = list[index];
      list[index] = SpaceMember(
        id: current.id,
        spaceId: current.spaceId,
        role: current.role,
        fields: current.fields,
        fcmToken: token,
      );
      _members[entry.key] = list;
    }
    _notify();
  }

  @override
  Stream<void> watchSpace(String spaceId) => const Stream.empty();

  DateTime _now() => (now?.call() ?? DateTime.now()).toUtc();

  Map<String, RemoteEventLock> _locksFor(String spaceId) {
    return _eventLocks.putIfAbsent(spaceId, () => <String, RemoteEventLock>{});
  }

  void _emitLocks(String spaceId) {
    final watcher = _lockWatchers[spaceId];
    if (watcher != null && !watcher.isClosed) watcher.add(null);
  }

  @override
  Future<RemoteEventLock?> acquireEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
    Duration ttl = eventLockTtl,
  }) async {
    await signInSubscriber();
    final uid = _uid ?? '';
    final clock = _now();
    final current = _locksFor(spaceId)[eventId];
    if (!canTakeEventLock(
      deviceId: deviceId,
      now: clock,
      holderDeviceId: current?.deviceId,
      expiresAt: current?.expiresAt,
    )) {
      return null;
    }
    final lock = RemoteEventLock(
      eventId: eventId,
      deviceId: deviceId,
      uid: uid,
      expiresAt: clock.add(ttl),
    );
    _locksFor(spaceId)[eventId] = lock;
    _emitLocks(spaceId);
    return lock;
  }

  @override
  Future<void> releaseEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
  }) async {
    final current = _locksFor(spaceId)[eventId];
    if (current == null || current.deviceId != deviceId) return;
    _locksFor(spaceId)[eventId] = RemoteEventLock(
      eventId: eventId,
      deviceId: current.deviceId,
      uid: current.uid,
      expiresAt: eventLockReleasedAt(),
    );
    _emitLocks(spaceId);
  }

  @override
  Future<List<RemoteEventLock>> listEventLocks(String spaceId) async {
    return List.unmodifiable(_locksFor(spaceId).values);
  }

  @override
  Stream<void> watchEventLocks(String spaceId) {
    final controller = _lockWatchers.putIfAbsent(
      spaceId,
      () => StreamController<void>.broadcast(),
    );
    return controller.stream;
  }

  @override
  Future<GroupPlan> createGroupPlan({
    required String spaceId,
    required String title,
    required List<PlanSlot> slots,
  }) async {
    await signInOwner();
    _touchWrite();
    final id = _uuid.v4();
    final token = _uuid.v4().replaceAll('-', '').substring(0, 12);
    final plan = GroupPlan(
      id: id,
      profileId: spaceId,
      token: token,
      title: title.trim().isEmpty ? 'Plan' : title.trim(),
      slots: slots,
      votes: const [],
      status: GroupPlanStatus.open,
    );
    _plans[id] = plan;
    _planByToken[token] = id;
    return plan;
  }

  @override
  Future<GroupPlan?> getPlanByToken(String token) async {
    final id = _planByToken[token.trim()];
    if (id == null) return null;
    return _plans[id];
  }

  @override
  Future<GroupPlan> castVote({
    required String token,
    required String participantName,
    required List<String> slotIds,
  }) async {
    await signInSubscriber();
    final plan = await getPlanByToken(token);
    if (plan == null) throw StateError('plan not found');
    _touchWrite();
    final vote = PlanVote(
      id: _uuid.v4(),
      participantName: participantName.trim().isEmpty
          ? memberDisplayName(const {})
          : participantName.trim(),
      slotIds: slotIds,
      createdAt: DateTime.now().toUtc(),
    );
    final updated = plan.copyWith(votes: [...plan.votes, vote]);
    _plans[plan.id] = updated;
    return updated;
  }

  /// Поднимает пространство для уже сохранённого профиля после перезапуска.
  void adoptProfile({
    required String id,
    required String name,
    required ProfileKind kind,
  }) {
    if (kind == ProfileKind.personal) return;
    if (_spaces.containsKey(id)) return;
    _uid ??= 'local-owner';
    final trimmed = name.trim().isEmpty ? 'Almanac' : name.trim();
    _spaces[id] = SpaceRecord(
      id: id,
      ownerId: _uid!,
      name: trimmed,
      kind: kind,
      inviteCode: _inviteFromId(id),
      joinFields: const [SpaceJoinField(id: 'name', label: 'Имя')],
    );
    _members[id] ??= [
      SpaceMember(
        id: _uid!,
        spaceId: id,
        role: ProfileRole.owner,
        fields: {'name': trimmed},
        fcmToken: _pushToken,
      ),
    ];
    _events[id] ??= [];
    _services[id] ??= [];
    _windows[id] ??= [];
    _requests[id] ??= [];
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': _uid,
      'pushToken': _pushToken,
      'spaces': {
        for (final entry in _spaces.entries)
          entry.key: _spaceToJson(entry.value),
      },
      'members': {
        for (final entry in _members.entries)
          entry.key: [for (final member in entry.value) _memberToJson(member)],
      },
      'events': {
        for (final entry in _events.entries)
          entry.key: [for (final event in entry.value) _eventToJson(event)],
      },
      'services': {
        for (final entry in _services.entries)
          entry.key: [
            for (final service in entry.value) _serviceToJson(service),
          ],
      },
      'windows': {
        for (final entry in _windows.entries)
          entry.key: [for (final window in entry.value) _windowToJson(window)],
      },
      'requests': {
        for (final entry in _requests.entries)
          entry.key: [
            for (final request in entry.value) _requestToJson(request),
          ],
      },
      'ownerBilling': _ownerBilling,
    };
  }

  void restoreFromJson(Map<String, dynamic>? json) {
    _restoring = true;
    try {
      _spaces.clear();
      _members.clear();
      _events.clear();
      _services.clear();
      _windows.clear();
      _requests.clear();
      _push.clear();
      _ownerBilling.clear();
      if (json == null || json.isEmpty) return;
      _uid = json['uid'] as String?;
      _pushToken = json['pushToken'] as String?;
      final billing = json['ownerBilling'];
      if (billing is Map) {
        for (final entry in billing.entries) {
          _ownerBilling[entry.key.toString()] = entry.value == true;
        }
      }
      final spaces = json['spaces'];
      if (spaces is Map) {
        for (final entry in spaces.entries) {
          final value = entry.value;
          if (value is Map) {
            final space = _spaceFromJson(Map<String, dynamic>.from(value));
            _spaces[space.id] = space;
          }
        }
      }
      _members.addAll(_decodeMembers(json['members']));
      _events.addAll(_decodeEvents(json['events']));
      _services.addAll(_decodeServices(json['services']));
      _windows.addAll(_decodeWindows(json['windows']));
      _requests.addAll(_decodeRequests(json['requests']));
    } finally {
      _restoring = false;
    }
  }

  static String _inviteFromId(String id) {
    final compact = id.replaceAll('-', '');
    if (compact.length >= 10) return compact.substring(0, 10);
    return compact.padRight(10, '0');
  }

  static Map<String, dynamic> _spaceToJson(SpaceRecord space) => {
    'id': space.id,
    'ownerId': space.ownerId,
    'name': space.name,
    'kind': space.kind.name,
    'inviteCode': space.inviteCode,
    'joinFields': [for (final field in space.joinFields) field.toJson()],
    'bookingOpen': space.bookingOpen,
    'rosterOpen': space.rosterOpen,
    'membersViewOnly': space.membersViewOnly,
  };

  static SpaceRecord _spaceFromJson(Map<String, dynamic> json) {
    final rawFields = json['joinFields'];
    return SpaceRecord(
      id: json['id'] as String? ?? '',
      ownerId: json['ownerId'] as String? ?? '',
      name: json['name'] as String? ?? 'Almanac',
      kind: profileKindFromName(
        json['kind'] as String?,
        fallback: ProfileKind.collaborative,
      ),
      inviteCode: json['inviteCode'] as String? ?? '',
      joinFields: [
        if (rawFields is List)
          for (final item in rawFields)
            if (item is Map)
              SpaceJoinField.fromJson(Map<String, dynamic>.from(item)),
      ],
      bookingOpen: json['bookingOpen'] == true,
      rosterOpen: json['rosterOpen'] == true,
      membersViewOnly: json['membersViewOnly'] == true,
    );
  }

  static Map<String, dynamic> _memberToJson(SpaceMember member) => {
    'id': member.id,
    'spaceId': member.spaceId,
    'role': member.role.name,
    'fields': member.fields,
    if (member.fcmToken != null) 'fcmToken': member.fcmToken,
  };

  static Map<String, List<SpaceMember>> _decodeMembers(Object? raw) {
    if (raw is! Map) return {};
    return {
      for (final entry in raw.entries)
        if (entry.value is List)
          entry.key.toString(): [
            for (final item in entry.value as List)
              if (item is Map)
                SpaceMember(
                  id: item['id'] as String? ?? '',
                  spaceId: item['spaceId'] as String? ?? entry.key.toString(),
                  role: profileRoleFromName(
                    item['role'] as String?,
                    fallback: ProfileRole.member,
                  ),
                  fields: {
                    if (item['fields'] is Map)
                      for (final field in (item['fields'] as Map).entries)
                        field.key.toString(): '${field.value}',
                  },
                  fcmToken: item['fcmToken'] as String?,
                ),
          ],
    };
  }

  static Map<String, dynamic> _eventToJson(SpaceEventRecord event) => {
    'id': event.id,
    'spaceId': event.spaceId,
    'authorId': event.authorId,
    'start': event.start.toIso8601String(),
    'end': event.end.toIso8601String(),
    'title': event.title,
    'updatedAt': event.updatedAt.toIso8601String(),
    'payload': event.payload,
  };

  static Map<String, List<SpaceEventRecord>> _decodeEvents(Object? raw) {
    if (raw is! Map) return {};
    return {
      for (final entry in raw.entries)
        if (entry.value is List)
          entry.key.toString(): [
            for (final item in entry.value as List)
              if (item is Map)
                SpaceEventRecord(
                  id: item['id'] as String? ?? '',
                  spaceId: item['spaceId'] as String? ?? entry.key.toString(),
                  authorId: item['authorId'] as String? ?? '',
                  start:
                      DateTime.tryParse('${item['start']}') ?? DateTime.now(),
                  end: DateTime.tryParse('${item['end']}') ?? DateTime.now(),
                  title: item['title'] as String? ?? '',
                  updatedAt:
                      DateTime.tryParse('${item['updatedAt']}') ??
                      DateTime.now().toUtc(),
                  payload: item['payload'] is Map
                      ? Map<String, dynamic>.from(item['payload'] as Map)
                      : const <String, dynamic>{},
                ),
          ],
    };
  }

  static Map<String, dynamic> _serviceToJson(SpaceService service) => {
    'id': service.id,
    ...spaceServiceFields(service),
  };

  static Map<String, List<SpaceService>> _decodeServices(Object? raw) {
    if (raw is! Map) return {};
    return {
      for (final entry in raw.entries)
        if (entry.value is List)
          entry.key.toString(): [
            for (final item in entry.value as List)
              if (item is Map)
                spaceServiceFromFields(
                  id: item['id'] as String? ?? '',
                  fields: Map<String, dynamic>.from(item),
                ),
          ],
    };
  }

  static Map<String, dynamic> _windowToJson(SpaceWorkWindow window) => {
    'id': window.id,
    ...spaceWorkWindowFields(window),
  };

  static Map<String, List<SpaceWorkWindow>> _decodeWindows(Object? raw) {
    if (raw is! Map) return {};
    return {
      for (final entry in raw.entries)
        if (entry.value is List)
          entry.key.toString(): [
            for (final item in entry.value as List)
              if (item is Map)
                spaceWorkWindowFromFields(
                  id: item['id'] as String? ?? '',
                  fields: Map<String, dynamic>.from(item),
                ),
          ],
    };
  }

  static Map<String, dynamic> _requestToJson(SpaceBookingRequest request) => {
    'id': request.id,
    'spaceId': request.spaceId,
    'serviceId': request.serviceId,
    'start': request.start.toIso8601String(),
    'end': request.end.toIso8601String(),
    'memberId': request.memberId,
    'fields': request.fields,
    'status': request.status.name,
  };

  static Map<String, List<SpaceBookingRequest>> _decodeRequests(Object? raw) {
    if (raw is! Map) return {};
    return {
      for (final entry in raw.entries)
        if (entry.value is List)
          entry.key.toString(): [
            for (final item in entry.value as List)
              if (item is Map)
                SpaceBookingRequest(
                  id: item['id'] as String? ?? '',
                  spaceId: item['spaceId'] as String? ?? entry.key.toString(),
                  serviceId: item['serviceId'] as String? ?? '',
                  start:
                      DateTime.tryParse('${item['start']}') ?? DateTime.now(),
                  end: DateTime.tryParse('${item['end']}') ?? DateTime.now(),
                  memberId: item['memberId'] as String? ?? '',
                  fields: {
                    if (item['fields'] is Map)
                      for (final field in (item['fields'] as Map).entries)
                        field.key.toString(): '${field.value}',
                  },
                  status: SpaceRequestStatus.values.firstWhere(
                    (value) => value.name == item['status'],
                    orElse: () => SpaceRequestStatus.confirmed,
                  ),
                ),
          ],
    };
  }
}
