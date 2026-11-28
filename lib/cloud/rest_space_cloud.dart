import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../calendar/calendar_types.dart';
import '../data/profiles/profile_kind.dart';
import '../data/remote/event_lock.dart';
import '../platform/group_plan_types.dart';
import 'cloud_features.dart';
import 'firebase_project_config.dart';
import 'firebase_rest_gateway.dart';
import 'firestore_rest_codec.dart';
import 'google_desktop_sign_in.dart';
import 'space_booking_slots.dart';
import 'space_cloud.dart';
import 'space_group_plan_codec.dart';
import 'space_quota.dart';
import 'space_sync_window.dart';
import 'space_types.dart';

final _ids = Random();

String firestoreStyleId([Random? random]) {
  final rng = random ?? _ids;
  const alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  return String.fromCharCodes(
    Iterable.generate(
      20,
      (_) => alphabet.codeUnitAt(rng.nextInt(alphabet.length)),
    ),
  );
}

class RestSpaceCloud implements SpaceCloud {
  RestSpaceCloud({
    required FirebaseProjectConfig config,
    http.Client? httpClient,
    RestAuthStore? authStore,
    GoogleIdTokenSource? googleIdToken,
    String Function()? newId,
    this.pollInterval = const Duration(seconds: 45),
    this.lockPollInterval = const Duration(seconds: 15),
    DateTime Function()? now,
  }) : _config = config,
       _googleIdToken = googleIdToken ?? (() => obtainGoogleIdToken(config)),
       _newId = newId ?? firestoreStyleId,
       _gateway = FirebaseRestGateway(
         config: config,
         store: authStore ?? SecureRestAuthStore(),
         httpClient: httpClient,
         now: now,
       );

  static RestSpaceCloud? _shared;

  static void resetShared() {
    _shared = null;
  }

  static void resetSharedForTest() => resetShared();

  factory RestSpaceCloud.shared(FirebaseProjectConfig config) {
    final current = _shared;
    if (current != null &&
        current._config.projectId == config.projectId &&
        current._config.apiKey == config.apiKey) {
      return current;
    }
    return _shared = RestSpaceCloud(config: config);
  }

  final FirebaseProjectConfig _config;
  final FirebaseRestGateway _gateway;
  final GoogleIdTokenSource _googleIdToken;
  final String Function() _newId;
  final Duration pollInterval;
  final Duration lockPollInterval;
  var _quotaExceeded = false;
  String? _pushToken;
  final _push = <SpacePush>[];

  @override
  bool get isConfigured => _config.isUsable;

  @override
  String? get currentUserId => _gateway.uid;

  @override
  bool get quotaExceeded => _quotaExceeded;

  @override
  List<SpacePush> get pushLog => List.unmodifiable(_push);

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FirebaseRestException catch (error) {
      if (error.isQuota) {
        _quotaExceeded = true;
        throw SpaceQuotaExceeded(error.message);
      }
      rethrow;
    }
  }

  @override
  Future<void> signInOwner() async {
    if (!isConfigured) throw StateError('space cloud disabled');
    await _gateway.restore();
    if (_gateway.isGoogle) return;
    final idToken = await _googleIdToken();
    if (idToken.isEmpty) {
      throw StateError('Google Sign-In did not return an id token');
    }
    await _gateway.signInWithGoogleIdToken(idToken);
  }

  @override
  Future<void> signInSubscriber() async {
    if (!isConfigured) throw StateError('space cloud disabled');
    await _gateway.restore();
    if (_gateway.uid != null) return;
    await _gateway.signInAnonymously();
  }

  @override
  Future<void> signOut() async {
    await _gateway.signOut();
  }

  @override
  Future<void> deleteCloudAccount({Iterable<String> spaceIds = const []}) {
    return _guard(() async {
      await _gateway.restore();
      final uid = _gateway.uid;
      if (uid == null || uid.isEmpty) return;
      for (final spaceId in spaceIds) {
        try {
          await _leaveOrDeleteSpace(spaceId: spaceId, uid: uid);
        } catch (_) {}
      }
      try {
        await _gateway.delete('ownerBilling/$uid');
      } catch (_) {}
      try {
        await _gateway.deleteAccount();
      } on FirebaseRestException catch (error) {
        if (!error.message.toUpperCase().contains('CREDENTIAL_TOO_OLD')) {
          rethrow;
        }
        final idToken = await _googleIdToken();
        if (idToken.isEmpty) rethrow;
        await _gateway.signInWithGoogleIdToken(idToken);
        await _gateway.deleteAccount();
      }
    });
  }

  Future<void> _leaveOrDeleteSpace({
    required String spaceId,
    required String uid,
  }) async {
    final space = await spaceById(spaceId);
    if (space == null) return;
    if (space.ownerId == uid) {
      if (space.inviteCode.isNotEmpty) {
        try {
          await _gateway.delete('invites/${space.inviteCode}');
        } catch (_) {}
      }
      await _gateway.delete('spaces/$spaceId/members/$uid');
      await _gateway.delete('spaces/$spaceId');
      return;
    }
    await _gateway.delete('spaces/$spaceId/members/$uid');
  }

  @override
  Future<SpaceRecord> createSpace({
    required String name,
    required ProfileKind kind,
    List<SpaceJoinField> joinFields = const [],
    String ownerName = '',
  }) {
    return _guard(() async {
      await signInOwner();
      final uid = _gateway.uid!;
      final spaceId = _newId();
      final inviteCode = spaceId.replaceAll('-', '').substring(0, 10);
      final fields = normalizeSpaceJoinFields(joinFields);
      final trimmed = name.trim().isEmpty ? 'Almanac' : name.trim();
      await _gateway.commit([
        RestWrite.update('spaces/$spaceId', {
          'ownerId': uid,
          'name': trimmed,
          'kind': kind.name,
          'inviteCode': inviteCode,
          'joinFields': [for (final field in fields) field.toJson()],
          'bookingOpen': kind == ProfileKind.booking,
          'rosterOpen': false,
          'membersViewOnly': false,
        }),
        RestWrite.update('invites/$inviteCode', {'spaceId': spaceId}),
        RestWrite.update('spaces/$spaceId/members/$uid', {
          'role': ProfileRole.owner.name,
          'fields': ownerMemberFields(ownerName),
          'fcmToken': _pushToken,
          'spaceId': spaceId,
        }),
      ]);
      return SpaceRecord(
        id: spaceId,
        ownerId: uid,
        name: trimmed,
        kind: kind,
        inviteCode: inviteCode,
        joinFields: fields,
        bookingOpen: kind == ProfileKind.booking,
      );
    });
  }

  @override
  Future<SpaceRecord> joinSpace({
    required String inviteCode,
    required Map<String, String> fields,
  }) {
    return _guard(() async {
      await signInSubscriber();
      final space = await spaceByInviteCode(inviteCode);
      if (space == null) throw StateError('space not found');
      final filled = validateJoinFields(
        schema: space.joinFields,
        fields: fields,
      );
      final uid = _gateway.uid!;
      final existing = await members(space.id);
      ensureCanJoinSpace(space: space, members: existing, uid: uid);
      if (existing.any((member) => member.id == uid)) {
        return space;
      }
      await _gateway.commit([
        RestWrite.update('spaces/${space.id}/members/$uid', {
          'role': ProfileRole.member.name,
          'fields': filled,
          'fcmToken': _pushToken,
          'spaceId': space.id,
        }),
      ]);
      return space;
    });
  }

  @override
  Future<void> deleteSpace(String spaceId) {
    return _guard(() async {
      await _gateway.restore();
      final uid = _gateway.uid;
      final space = await spaceById(spaceId);
      if (space == null) return;
      if (uid == null || uid.isEmpty || space.ownerId != uid) {
        throw StateError('owner required');
      }
      final people = await members(spaceId);
      for (final member in people) {
        try {
          await _gateway.delete('spaces/$spaceId/members/${member.id}');
        } catch (_) {}
      }
      if (space.inviteCode.isNotEmpty) {
        try {
          await _gateway.delete('invites/${space.inviteCode}');
        } catch (_) {}
      }
      await _gateway.delete('spaces/$spaceId');
    });
  }

  @override
  Future<void> removeMember({
    required String spaceId,
    required String memberId,
  }) {
    return _guard(() async {
      final space = await spaceById(spaceId);
      if (space == null) return;
      if (space.ownerId == memberId) {
        throw StateError('owner required');
      }
      await _gateway.delete('spaces/$spaceId/members/$memberId');
    });
  }

  @override
  Future<SpaceRecord?> spaceById(String spaceId) async {
    if (!isConfigured) return null;
    final doc = await _gateway.getDocument('spaces/$spaceId');
    if (doc == null) return null;
    return _spaceFrom(doc);
  }

  @override
  Future<SpaceRecord?> spaceByInviteCode(String code) async {
    if (!isConfigured) return null;
    final needle = code.trim();
    if (needle.isEmpty) return null;
    final invite = await _gateway.getDocument('invites/$needle');
    final spaceId = invite?.fields['spaceId'] as String?;
    if (spaceId == null || spaceId.isEmpty) return null;
    return spaceById(spaceId);
  }

  @override
  Future<List<SpaceMember>> members(String spaceId) async {
    if (!isConfigured) return const [];
    final docs = await _gateway.listDocuments('spaces/$spaceId/members');
    return [for (final doc in docs) _memberFrom(spaceId, doc)];
  }

  @override
  Future<void> setJoinFields(String spaceId, List<SpaceJoinField> fields) {
    return _guard(() async {
      final normalized = normalizeSpaceJoinFields(fields);
      await _gateway.patch(
        'spaces/$spaceId',
        {
          'joinFields': [for (final field in normalized) field.toJson()],
        },
        updateMask: const ['joinFields'],
      );
    });
  }

  @override
  Future<void> setSpaceFlags(
    String spaceId, {
    bool? bookingOpen,
    bool? rosterOpen,
    bool? membersViewOnly,
  }) {
    return _guard(() async {
      final patch = <String, dynamic>{
        if (bookingOpen != null) 'bookingOpen': bookingOpen,
        if (rosterOpen != null) 'rosterOpen': rosterOpen,
        if (membersViewOnly != null) 'membersViewOnly': membersViewOnly,
      };
      if (patch.isEmpty) return;
      await _gateway.patch(
        'spaces/$spaceId',
        patch,
        updateMask: patch.keys.toList(),
      );
    });
  }

  @override
  Future<bool> ownerBillingSubscribed() async {
    if (!isConfigured) return false;
    try {
      await _gateway.restore();
      final uid = _gateway.uid;
      if (uid == null || uid.isEmpty) return false;
      final doc = await _gateway.getDocument('ownerBilling/$uid');
      return doc?.fields['subscribed'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> setOwnerBilling({required bool subscribed}) {
    return _guard(() async {
      await _gateway.restore();
      final uid = _gateway.uid;
      if (uid == null || uid.isEmpty) return;
      await _gateway.patch(
        'ownerBilling/$uid',
        {'subscribed': subscribed},
        updateMask: const ['subscribed'],
      );
    });
  }

  Future<void> _ensureCanMutateEvents(String spaceId) async {
    final space = await spaceById(spaceId);
    final people = space == null
        ? const <SpaceMember>[]
        : await members(spaceId);
    if (!canMutateSpaceEvents(
      space: space,
      uid: currentUserId,
      members: people,
    )) {
      throw StateError('Space is view-only');
    }
  }

  @override
  Future<void> upsertEvent(SpaceEventRecord event) {
    return _guard(() async {
      await _ensureCanMutateEvents(event.spaceId);
      await _gateway.commit([
        RestWrite.update('spaces/${event.spaceId}/events/${event.id}', {
          'spaceId': event.spaceId,
          'authorId': event.authorId,
          'start': event.start.toUtc(),
          'end': event.end.toUtc(),
          'title': event.title,
          'updatedAt': event.updatedAt.toUtc(),
          'payload': event.payload,
        }),
      ]);
      _push.add(
        SpacePush(
          spaceId: event.spaceId,
          title: event.title,
          body: event.title,
          eventId: event.id,
        ),
      );
    });
  }

  @override
  Future<void> deleteEvent({required String spaceId, required String eventId}) {
    return _guard(() async {
      await _ensureCanMutateEvents(spaceId);
      await _gateway.delete('spaces/$spaceId/events/$eventId');
    });
  }

  @override
  Future<List<SpaceEventRecord>> eventsInWindow({
    required String spaceId,
    required DateTime start,
    required DateTime end,
  }) async {
    if (!isConfigured) return const [];
    final window = DateTimeRange(start: start, end: end);
    final lower = start.subtract(const Duration(days: 2)).toUtc();
    final docs = await _gateway.runQuery(
      parent: 'spaces/$spaceId',
      structuredQuery: {
        'from': [
          {'collectionId': 'events'},
        ],
        'where': {
          'compositeFilter': {
            'op': 'AND',
            'filters': [
              {
                'fieldFilter': {
                  'field': {'fieldPath': 'start'},
                  'op': 'GREATER_THAN_OR_EQUAL',
                  'value': {'timestampValue': lower.toIso8601String()},
                },
              },
              {
                'fieldFilter': {
                  'field': {'fieldPath': 'start'},
                  'op': 'LESS_THAN',
                  'value': {'timestampValue': end.toUtc().toIso8601String()},
                },
              },
            ],
          },
        },
      },
    );
    return [
      for (final doc in docs)
        if (eventOverlapsSyncWindow(
          start: _asDate(doc.fields['start']) ?? start,
          end: _asDate(doc.fields['end']) ?? end,
          window: window,
        ))
          _eventFrom(spaceId, doc),
    ];
  }

  @override
  Future<void> setServices(String spaceId, List<SpaceService> services) async {
    await _replaceCollection(
      path: 'spaces/$spaceId/services',
      docs: [
        for (final service in services)
          RestWrite.update(
            'spaces/$spaceId/services/${service.id}',
            spaceServiceFields(service),
          ),
      ],
    );
    if (services.isNotEmpty) {
      await setSpaceFlags(spaceId, bookingOpen: true);
    }
  }

  @override
  Future<List<SpaceService>> services(String spaceId) async {
    if (!isConfigured) return const [];
    final docs = await _gateway.listDocuments('spaces/$spaceId/services');
    return [
      for (final doc in docs)
        spaceServiceFromFields(id: doc.id, fields: doc.fields),
    ];
  }

  @override
  Future<void> setWorkWindows(String spaceId, List<SpaceWorkWindow> windows) {
    return _replaceCollection(
      path: 'spaces/$spaceId/windows',
      docs: [
        for (final window in windows)
          RestWrite.update(
            'spaces/$spaceId/windows/${window.id}',
            spaceWorkWindowFields(window),
          ),
      ],
    );
  }

  @override
  Future<List<SpaceWorkWindow>> workWindows(String spaceId) async {
    if (!isConfigured) return const [];
    final docs = await _gateway.listDocuments('spaces/$spaceId/windows');
    return [
      for (final doc in docs)
        spaceWorkWindowFromFields(id: doc.id, fields: doc.fields),
    ];
  }

  @override
  Future<SpaceBookingRequest> bookSlot({
    required String spaceId,
    required String serviceId,
    required DateTime start,
    required DateTime end,
    required Map<String, String> fields,
  }) {
    return _guard(() async {
      await signInSubscriber();
      var space = await spaceById(spaceId);
      if (space == null) throw StateError('space not found');
      space = await ensureBookingOpenForOwner(
        space: space,
        uid: _gateway.uid,
        open: () => setSpaceFlags(spaceId, bookingOpen: true),
      );
      final uid = _gateway.uid!;
      final slotKey = spaceSlotLockId(start: start, serviceId: serviceId);
      final requestId = _newId();
      final bookingId = 'event-from-session-$requestId';
      final title = memberDisplayName(fields);
      final listed = await services(spaceId);
      SpaceService? service;
      for (final item in listed) {
        if (item.id == serviceId) service = item;
      }
      final capacity = bookingSlotCapacityOf(service);
      var lockPath = 'spaces/$spaceId/slotLocks/$slotKey';
      if (capacity > 1) {
        String? free;
        for (var seat = 0; seat < capacity; seat++) {
          final path =
              'spaces/$spaceId/slotLocks/${spaceSlotSeatLockId(start: start, serviceId: serviceId, seat: seat)}';
          final existing = await _gateway.getDocument(path);
          if (existing == null) {
            free = path;
            break;
          }
        }
        if (free == null) throw StateError('slot taken');
        lockPath = free;
      }
      try {
        await _gateway.commit([
          RestWrite.update(lockPath, {
            'requestId': requestId,
            'serviceId': serviceId,
            'start': start.toUtc(),
            'end': end.toUtc(),
          }, exists: false),
          RestWrite.update('spaces/$spaceId/requests/$requestId', {
            'spaceId': spaceId,
            'serviceId': serviceId,
            'start': start.toUtc(),
            'end': end.toUtc(),
            'memberId': uid,
            'fields': fields,
            'status': SpaceRequestStatus.confirmed.name,
          }),
          RestWrite.update('spaces/$spaceId/events/$bookingId', {
            'spaceId': spaceId,
            'authorId': uid,
            'start': start.toUtc(),
            'end': end.toUtc(),
            'title': title,
            'updatedAt': DateTime.now().toUtc(),
            'payload': spaceBookingEventPayload(
              title: title,
              requestId: requestId,
              fields: fields,
              schema: service?.formFields ?? const [],
            ),
          }),
        ]);
      } on FirebaseRestException catch (error) {
        if (error.isPrecondition) throw StateError('slot taken');
        rethrow;
      }
      _push.add(
        SpacePush(
          spaceId: spaceId,
          title: title,
          body: 'booking',
          eventId: bookingId,
        ),
      );
      return SpaceBookingRequest(
        id: requestId,
        spaceId: spaceId,
        serviceId: serviceId,
        start: start,
        end: end,
        memberId: uid,
        fields: fields,
        status: SpaceRequestStatus.confirmed,
      );
    });
  }

  @override
  Future<List<SpaceBookingRequest>> requests(String spaceId) async {
    if (!isConfigured) return const [];
    final docs = await _gateway.listDocuments('spaces/$spaceId/requests');
    return [for (final doc in docs) _requestFrom(spaceId, doc)];
  }

  @override
  Future<void> decideRequest({
    required String spaceId,
    required String requestId,
    required SpaceRequestStatus status,
  }) {
    return _guard(() async {
      await _gateway.patch(
        'spaces/$spaceId/requests/$requestId',
        {'status': status.name},
        updateMask: const ['status'],
      );
    });
  }

  @override
  Future<void> cancelBooking({
    required String spaceId,
    required String requestId,
  }) {
    return _guard(() async {
      final doc = await _gateway.getDocument(
        'spaces/$spaceId/requests/$requestId',
      );
      if (doc == null) return;
      final request = _requestFrom(spaceId, doc);
      final slotKey = spaceSlotLockId(
        start: request.start,
        serviceId: request.serviceId,
      );
      final listed = await services(spaceId);
      SpaceService? service;
      for (final item in listed) {
        if (item.id == request.serviceId) service = item;
      }
      final deletes = <RestWrite>[
        RestWrite.deleteDoc('spaces/$spaceId/slotLocks/$slotKey'),
      ];
      for (var seat = 0; seat < bookingLockSeatScanCount(service); seat++) {
        final path =
            'spaces/$spaceId/slotLocks/${spaceSlotSeatLockId(start: request.start, serviceId: request.serviceId, seat: seat)}';
        final lock = await _gateway.getDocument(path);
        if (lock?.fields['requestId'] == requestId) {
          deletes.add(RestWrite.deleteDoc(path));
        }
      }
      await _gateway.commit([
        RestWrite.update(
          'spaces/$spaceId/requests/$requestId',
          {'status': SpaceRequestStatus.rejected.name},
          updateMask: const ['status'],
        ),
        RestWrite.deleteDoc(
          'spaces/$spaceId/events/${AppEvent.bookingEventId(requestId)}',
        ),
        ...deletes,
      ]);
    });
  }

  @override
  Future<void> rescheduleBooking({
    required String spaceId,
    required String requestId,
    required DateTime start,
    required DateTime end,
  }) {
    return _guard(() async {
      final doc = await _gateway.getDocument(
        'spaces/$spaceId/requests/$requestId',
      );
      if (doc == null) throw StateError('request not found');
      final request = _requestFrom(spaceId, doc);
      final oldKey = spaceSlotLockId(
        start: request.start,
        serviceId: request.serviceId,
      );
      final newKey = spaceSlotLockId(
        start: start,
        serviceId: request.serviceId,
      );
      final listed = await services(spaceId);
      SpaceService? service;
      for (final item in listed) {
        if (item.id == request.serviceId) service = item;
      }
      final capacity = bookingSlotCapacityOf(service);
      final bookingId = AppEvent.bookingEventId(requestId);
      final eventDoc = await _gateway.getDocument(
        'spaces/$spaceId/events/$bookingId',
      );
      final payload = eventDoc?.fields['payload'] is Map
          ? Map<String, dynamic>.from(eventDoc!.fields['payload'] as Map)
          : <String, dynamic>{};
      payload['start'] = start.toUtc().toIso8601String();
      payload['end'] = end.toUtc().toIso8601String();
      final writes = <RestWrite>[
        RestWrite.update(
          'spaces/$spaceId/requests/$requestId',
          {'start': start.toUtc(), 'end': end.toUtc()},
          updateMask: const ['start', 'end'],
        ),
        RestWrite.update(
          'spaces/$spaceId/events/$bookingId',
          {
            'start': start.toUtc(),
            'end': end.toUtc(),
            'updatedAt': DateTime.now().toUtc(),
            'payload': payload,
          },
          updateMask: const ['start', 'end', 'updatedAt', 'payload'],
        ),
      ];
      if (capacity <= 1) {
        if (oldKey == newKey) {
          writes.add(
            RestWrite.update('spaces/$spaceId/slotLocks/$oldKey', {
              'requestId': requestId,
              'serviceId': request.serviceId,
              'start': start.toUtc(),
              'end': end.toUtc(),
            }),
          );
        } else {
          writes.addAll([
            RestWrite.deleteDoc('spaces/$spaceId/slotLocks/$oldKey'),
            RestWrite.update('spaces/$spaceId/slotLocks/$newKey', {
              'requestId': requestId,
              'serviceId': request.serviceId,
              'start': start.toUtc(),
              'end': end.toUtc(),
            }, exists: false),
          ]);
        }
      } else if (oldKey != newKey) {
        String? free;
        for (var seat = 0; seat < capacity; seat++) {
          final path =
              'spaces/$spaceId/slotLocks/${spaceSlotSeatLockId(start: start, serviceId: request.serviceId, seat: seat)}';
          final existing = await _gateway.getDocument(path);
          if (existing == null) {
            free = path;
            break;
          }
        }
        if (free == null) throw StateError('slot taken');
        writes.add(RestWrite.deleteDoc('spaces/$spaceId/slotLocks/$oldKey'));
        for (var seat = 0; seat < bookingLockSeatScanCount(service); seat++) {
          final path =
              'spaces/$spaceId/slotLocks/${spaceSlotSeatLockId(start: request.start, serviceId: request.serviceId, seat: seat)}';
          final lock = await _gateway.getDocument(path);
          if (lock?.fields['requestId'] == requestId) {
            writes.add(RestWrite.deleteDoc(path));
          }
        }
        writes.add(
          RestWrite.update(free, {
            'requestId': requestId,
            'serviceId': request.serviceId,
            'start': start.toUtc(),
            'end': end.toUtc(),
          }, exists: false),
        );
      }
      try {
        await _gateway.commit(writes);
      } on FirebaseRestException catch (error) {
        if (error.isPrecondition) throw StateError('slot taken');
        rethrow;
      }
    });
  }

  @override
  Future<void> registerPushToken(
    String token, {
    Iterable<String> spaceIds = const [],
  }) async {
    _pushToken = token;
    await _gateway.restore();
    final uid = _gateway.uid;
    if (uid == null || !isConfigured) return;
    final known = spaceIds.where((id) => id.isNotEmpty).toSet();
    if (known.isNotEmpty) {
      for (final spaceId in known) {
        final member = await _gateway.getDocument(
          'spaces/$spaceId/members/$uid',
        );
        if (member != null) {
          await _gateway.patch(
            'spaces/$spaceId/members/$uid',
            {'fcmToken': token},
            updateMask: const ['fcmToken'],
          );
        }
      }
      return;
    }
    final memberships = await _gateway.runQuery(
      parent: '',
      structuredQuery: {
        'from': [
          {'collectionId': 'members', 'allDescendants': true},
        ],
      },
    );
    for (final doc in memberships) {
      if (doc.id != uid) continue;
      final spaceId = doc.fields['spaceId'] as String? ?? '';
      if (spaceId.isEmpty) continue;
      await _gateway.patch(
        'spaces/$spaceId/members/$uid',
        {'fcmToken': token},
        updateMask: const ['fcmToken'],
      );
    }
  }

  @override
  Stream<void> watchSpace(String spaceId) {
    if (!isConfigured) return const Stream.empty();
    return Stream<void>.multi((listener) {
      var stopped = false;
      Future<void> loop() async {
        listener.add(null);
        while (!stopped) {
          await Future<void>.delayed(pollInterval);
          if (stopped) return;
          listener.add(null);
        }
      }

      listener.onPause = () {
        stopped = true;
      };
      listener.onResume = () {
        stopped = false;
        unawaited(loop());
      };
      listener.onCancel = () {
        stopped = true;
      };
      unawaited(loop());
    });
  }

  RemoteEventLock _eventLockFrom(RestDocument doc) {
    return RemoteEventLock(
      eventId: doc.id,
      deviceId: '${doc.fields['deviceId'] ?? ''}',
      uid: '${doc.fields['uid'] ?? ''}',
      expiresAt: parseEventLockExpires(doc.fields['expiresAt']),
    );
  }

  Map<String, dynamic> _eventLockFields(RemoteEventLock lock) => {
    'eventId': lock.eventId,
    'deviceId': lock.deviceId,
    'uid': lock.uid,
    'expiresAt': lock.expiresAt.toUtc(),
  };

  @override
  Future<RemoteEventLock?> acquireEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
    Duration ttl = eventLockTtl,
  }) {
    return _guard(() async {
      await signInSubscriber();
      final uid = _gateway.uid;
      if (uid == null || uid.isEmpty) return null;
      final path = 'spaces/$spaceId/eventLocks/$eventId';
      final existing = await _gateway.getDocument(path);
      final now = DateTime.now().toUtc();
      RemoteEventLock? current;
      if (existing != null) current = _eventLockFrom(existing);
      if (!canTakeEventLock(
        deviceId: deviceId,
        now: now,
        holderDeviceId: current?.deviceId,
        expiresAt: current?.expiresAt,
      )) {
        return null;
      }
      final lock = RemoteEventLock(
        eventId: eventId,
        deviceId: deviceId,
        uid: uid,
        expiresAt: now.add(ttl),
      );
      try {
        await _gateway.commit([
          RestWrite.update(
            path,
            _eventLockFields(lock),
            exists: current == null ? false : null,
          ),
        ]);
      } on FirebaseRestException catch (error) {
        if (error.isPrecondition) return null;
        rethrow;
      }
      return lock;
    });
  }

  @override
  Future<void> releaseEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
  }) {
    return _guard(() async {
      final path = 'spaces/$spaceId/eventLocks/$eventId';
      final existing = await _gateway.getDocument(path);
      if (existing == null) return;
      final current = _eventLockFrom(existing);
      if (current.deviceId != deviceId) return;
      final released = RemoteEventLock(
        eventId: eventId,
        deviceId: current.deviceId,
        uid: current.uid,
        expiresAt: eventLockReleasedAt(),
      );
      await _gateway.commit([
        RestWrite.update(path, _eventLockFields(released)),
      ]);
    });
  }

  @override
  Future<List<RemoteEventLock>> listEventLocks(String spaceId) {
    return _guard(() async {
      if (!isConfigured) return const <RemoteEventLock>[];
      final docs = await _gateway.listDocuments('spaces/$spaceId/eventLocks');
      return [for (final doc in docs) _eventLockFrom(doc)];
    });
  }

  @override
  Stream<void> watchEventLocks(String spaceId) {
    if (!isConfigured) return const Stream.empty();
    return Stream<void>.multi((listener) {
      var stopped = false;
      Future<void> loop() async {
        listener.add(null);
        while (!stopped) {
          await Future<void>.delayed(lockPollInterval);
          if (stopped) return;
          listener.add(null);
        }
      }

      listener.onPause = () {
        stopped = true;
      };
      listener.onResume = () {
        stopped = false;
        unawaited(loop());
      };
      listener.onCancel = () {
        stopped = true;
      };
      unawaited(loop());
    });
  }

  @override
  Future<GroupPlan> createGroupPlan({
    required String spaceId,
    required String title,
    required List<PlanSlot> slots,
  }) {
    return _guard(() async {
      await signInOwner();
      final planId = _newId();
      final token = planId.replaceAll('-', '').substring(0, 12);
      final plan = GroupPlan(
        id: planId,
        profileId: spaceId,
        token: token,
        title: title.trim().isEmpty ? 'Plan' : title.trim(),
        slots: slots,
        votes: const [],
        status: GroupPlanStatus.open,
      );
      await _gateway.commit([
        RestWrite.update(
          'spaces/$spaceId/plans/$planId',
          groupPlanToSpaceFields(plan),
        ),
        RestWrite.update('planInvites/$token', {
          'spaceId': spaceId,
          'planId': planId,
        }),
      ]);
      return plan;
    });
  }

  @override
  Future<GroupPlan?> getPlanByToken(String token) async {
    if (!isConfigured) return null;
    final invite = await _gateway.getDocument('planInvites/${token.trim()}');
    final spaceId = invite?.fields['spaceId'] as String?;
    final planId = invite?.fields['planId'] as String?;
    if (spaceId == null || planId == null) return null;
    final doc = await _gateway.getDocument('spaces/$spaceId/plans/$planId');
    if (doc == null) return null;
    final votes = await _gateway.listDocuments(
      'spaces/$spaceId/plans/$planId/votes',
    );
    return groupPlanFromSpaceFields(
      id: doc.id,
      spaceId: spaceId,
      data: doc.fields,
      votes: [
        for (final vote in votes) planVoteFromFields(vote.id, vote.fields),
      ],
    );
  }

  @override
  Future<GroupPlan> castVote({
    required String token,
    required String participantName,
    required List<String> slotIds,
  }) {
    return _guard(() async {
      await signInSubscriber();
      final plan = await getPlanByToken(token);
      if (plan == null) throw StateError('plan not found');
      final voteId = _newId();
      final vote = PlanVote(
        id: voteId,
        participantName: participantName.trim().isEmpty
            ? memberDisplayName(const {})
            : participantName.trim(),
        slotIds: slotIds,
        createdAt: DateTime.now().toUtc(),
      );
      await _gateway.commit([
        RestWrite.update(
          'spaces/${plan.profileId}/plans/${plan.id}/votes/$voteId',
          {
            'participantName': vote.participantName,
            'slotIds': vote.slotIds,
            'createdAt': vote.createdAt.toIso8601String(),
          },
        ),
      ]);
      return plan.copyWith(votes: [...plan.votes, vote]);
    });
  }

  Future<void> _replaceCollection({
    required String path,
    required List<RestWrite> docs,
  }) {
    return _guard(() async {
      final existing = await _gateway.listDocuments(path);
      await _gateway.commit([
        for (final doc in existing) RestWrite.deleteDoc('$path/${doc.id}'),
        ...docs,
      ]);
    });
  }

  SpaceRecord _spaceFrom(RestDocument doc) {
    final data = doc.fields;
    final kind = profileKindFromName(
      data['kind'] as String?,
      fallback: ProfileKind.collaborative,
    );
    final rawFields = data['joinFields'];
    return SpaceRecord(
      id: doc.id,
      ownerId: data['ownerId'] as String? ?? '',
      name: data['name'] as String? ?? 'Almanac',
      kind: kind == ProfileKind.personal ? ProfileKind.collaborative : kind,
      inviteCode: data['inviteCode'] as String? ?? '',
      joinFields: [
        if (rawFields is List)
          for (final item in rawFields)
            if (item is Map)
              SpaceJoinField.fromJson(Map<String, dynamic>.from(item)),
      ],
      bookingOpen: data['bookingOpen'] == true,
      rosterOpen: data['rosterOpen'] == true,
      membersViewOnly: data['membersViewOnly'] == true,
    );
  }

  SpaceMember _memberFrom(String spaceId, RestDocument doc) {
    final data = doc.fields;
    final rawFields = data['fields'];
    return SpaceMember(
      id: doc.id,
      spaceId: spaceId,
      role: profileRoleFromName(
        data['role'] as String?,
        fallback: ProfileRole.member,
      ),
      fields: {
        if (rawFields is Map)
          for (final entry in rawFields.entries)
            entry.key.toString(): '${entry.value}',
      },
      fcmToken: data['fcmToken'] as String?,
    );
  }

  SpaceEventRecord _eventFrom(String spaceId, RestDocument doc) {
    final data = doc.fields;
    final payload = data['payload'];
    return SpaceEventRecord(
      id: doc.id,
      spaceId: spaceId,
      authorId: data['authorId'] as String? ?? '',
      start: _asDate(data['start']) ?? DateTime.now(),
      end: _asDate(data['end']) ?? DateTime.now(),
      title: data['title'] as String? ?? '',
      updatedAt: _asDate(data['updatedAt']) ?? DateTime.now().toUtc(),
      payload: payload is Map
          ? Map<String, dynamic>.from(payload)
          : const <String, dynamic>{},
    );
  }

  SpaceBookingRequest _requestFrom(String spaceId, RestDocument doc) {
    final data = doc.fields;
    final rawFields = data['fields'];
    return SpaceBookingRequest(
      id: doc.id,
      spaceId: spaceId,
      serviceId: data['serviceId'] as String? ?? '',
      start: _asDate(data['start']) ?? DateTime.now(),
      end: _asDate(data['end']) ?? DateTime.now(),
      memberId: data['memberId'] as String? ?? '',
      fields: {
        if (rawFields is Map)
          for (final entry in rawFields.entries)
            entry.key.toString(): '${entry.value}',
      },
      status: SpaceRequestStatus.values.firstWhere(
        (value) => value.name == data['status'],
        orElse: () => SpaceRequestStatus.confirmed,
      ),
    );
  }

  DateTime? _asDate(Object? value) => parseFirestoreTimestamp(value);
}
