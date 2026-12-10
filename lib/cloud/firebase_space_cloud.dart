import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../calendar/calendar_types.dart';
import '../data/profiles/profile_kind.dart';
import '../data/remote/event_lock.dart';
import '../platform/group_plan_types.dart';
import 'cloud_features.dart';
import 'firebase_bootstrap.dart';
import 'space_booking_slots.dart';
import 'space_cloud.dart';
import 'space_group_plan_codec.dart';
import 'space_invite_doc.dart';
import 'space_quota.dart';
import 'space_sync_window.dart';
import 'space_types.dart';

class FirebaseSpaceCloud implements SpaceCloud {
  FirebaseSpaceCloud({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  var _quotaExceeded = false;
  String? _pushToken;
  final _push = <SpacePush>[];
  static Future<void>? _googleSignInInit;

  @override
  bool get isConfigured => isFirebaseAppReady();

  @override
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  bool get quotaExceeded => _quotaExceeded;

  @override
  List<SpacePush> get pushLog => List.unmodifiable(_push);

  CollectionReference<Map<String, dynamic>> get _spaces =>
      _db.collection('spaces');

  CollectionReference<Map<String, dynamic>> get _invites =>
      _db.collection('invites');

  DocumentReference<Map<String, dynamic>> _spaceRef(String id) =>
      _spaces.doc(id);

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FirebaseException catch (error) {
      if (isSpaceQuotaError(error)) {
        _quotaExceeded = true;
        throw SpaceQuotaExceeded(error.message ?? 'cloud full');
      }
      rethrow;
    }
  }

  @override
  Future<void> signInOwner() async {
    if (!isConfigured) throw StateError('space cloud disabled');
    final current = _auth.currentUser;
    if (current != null &&
        current.providerData.any((info) => info.providerId == 'google.com')) {
      return;
    }
    await _ensureGoogleSignInInitialized();
    final googleUser = await GoogleSignIn.instance.authenticate();
    final idToken = googleUser.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Google Sign-In did not return an id token');
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    await _auth.signInWithCredential(credential);
  }

  static Future<void> _ensureGoogleSignInInitialized() {
    final existing = _googleSignInInit;
    if (existing != null) return existing;
    final started = GoogleSignIn.instance.initialize(
      serverClientId: nativeGoogleServerClientId(),
    );
    _googleSignInInit = started;
    return started;
  }

  @override
  Future<void> signInSubscriber() async {
    if (!isConfigured) throw StateError('space cloud disabled');
    if (_auth.currentUser != null) return;
    await _auth.signInAnonymously();
  }

  @override
  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  @override
  Future<void> deleteCloudAccount({Iterable<String> spaceIds = const []}) {
    return _guard(() async {
      final uid = _auth.currentUser?.uid;
      if (uid == null) return;
      for (final spaceId in spaceIds) {
        try {
          await _leaveOrDeleteSpace(spaceId: spaceId, uid: uid);
        } catch (_) {}
      }
      try {
        await _db.collection('ownerBilling').doc(uid).delete();
      } catch (_) {}
      await _deleteAuthUser();
      await signOut();
    });
  }

  Future<void> _leaveOrDeleteSpace({
    required String spaceId,
    required String uid,
  }) async {
    final space = await spaceById(spaceId);
    if (space == null) return;
    final memberRef = _spaceRef(spaceId).collection('members').doc(uid);
    if (space.ownerId == uid) {
      if (space.inviteCode.isNotEmpty) {
        try {
          await _invites.doc(space.inviteCode).delete();
        } catch (_) {}
      }
      await memberRef.delete();
      await _spaceRef(spaceId).delete();
      return;
    }
    await memberRef.delete();
  }

  Future<void> _deleteAuthUser() async {
    var user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.delete();
    } on FirebaseAuthException catch (error) {
      if (error.code != 'requires-recent-login') rethrow;
      if (!user.providerData.any((info) => info.providerId == 'google.com')) {
        rethrow;
      }
      await _reauthenticateGoogle();
      user = _auth.currentUser;
      await user?.delete();
    }
  }

  Future<void> _reauthenticateGoogle() async {
    await _ensureGoogleSignInInitialized();
    final googleUser = await GoogleSignIn.instance.authenticate();
    final idToken = googleUser.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Google Sign-In did not return an id token');
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final current = _auth.currentUser;
    if (current == null) return;
    await current.reauthenticateWithCredential(credential);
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
      final uid = _auth.currentUser!.uid;
      final spaceRef = _spaces.doc();
      final inviteCode = spaceRef.id.replaceAll('-', '').substring(0, 10);
      final fields = normalizeSpaceJoinFields(joinFields);
      final trimmed = name.trim().isEmpty ? 'Almanac' : name.trim();
      final data = {
        'ownerId': uid,
        'name': trimmed,
        'kind': kind.name,
        'inviteCode': inviteCode,
        'joinFields': [for (final field in fields) field.toJson()],
        'bookingOpen': kind == ProfileKind.booking,
        'rosterOpen': false,
        'membersViewOnly': false,
      };
      final batch = _db.batch();
      batch.set(spaceRef, data);
      batch.set(
        _invites.doc(inviteCode),
        spaceInviteFields(
          spaceId: spaceRef.id,
          ownerId: uid,
          name: trimmed,
          kind: kind,
          inviteCode: inviteCode,
          joinFields: fields,
          bookingOpen: kind == ProfileKind.booking,
          rosterOpen: false,
          membersViewOnly: false,
          memberCount: 1,
        ),
      );
      batch.set(spaceRef.collection('members').doc(uid), {
        'role': ProfileRole.owner.name,
        'fields': ownerMemberFields(ownerName),
        'fcmToken': _pushToken,
        'spaceId': spaceRef.id,
      });
      await batch.commit();
      return SpaceRecord(
        id: spaceRef.id,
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
      final needle = inviteCode.trim();
      final inviteSnap = await _invites.doc(needle).get();
      final inviteData = inviteSnap.data();
      final space = spaceRecordFromInvite(inviteData ?? const {});
      if (space == null) throw StateError('space not found');
      final filled = validateJoinFields(
        schema: space.joinFields,
        fields: fields,
      );
      final uid = _auth.currentUser!.uid;
      final self = await _spaceRef(
        space.id,
      ).collection('members').doc(uid).get();
      if (self.exists) return space;
      final count = inviteMemberCount(inviteData);
      if (count == null) throw StateError('invite incomplete');
      if (!canUseCloudFeature(
        CloudFeature.joinByLink,
        subscribed: space.rosterOpen,
        memberCount: count,
      )) {
        throw const SpaceSubscriptionNeeded();
      }
      final nextInvite = Map<String, dynamic>.from(inviteData!);
      nextInvite['memberCount'] = count + 1;
      final batch = _db.batch();
      batch.set(_invites.doc(needle), nextInvite);
      batch.set(_spaceRef(space.id).collection('members').doc(uid), {
        'role': ProfileRole.member.name,
        'fields': filled,
        'fcmToken': _pushToken,
        'spaceId': space.id,
        'inviteCode': needle,
      });
      try {
        await batch.commit();
      } on FirebaseException catch (error) {
        if (error.code == 'permission-denied') {
          throw const SpaceSubscriptionNeeded();
        }
        rethrow;
      }
      return space;
    });
  }

  @override
  Future<void> deleteSpace(String spaceId) {
    return _guard(() async {
      final uid = _auth.currentUser?.uid;
      final space = await spaceById(spaceId);
      if (space == null) return;
      if (uid == null || space.ownerId != uid) {
        throw StateError('owner required');
      }
      final people = await members(spaceId);
      for (final member in people) {
        try {
          await _spaceRef(
            spaceId,
          ).collection('members').doc(member.id).delete();
        } catch (_) {}
      }
      if (space.inviteCode.isNotEmpty) {
        try {
          await _invites.doc(space.inviteCode).delete();
        } catch (_) {}
      }
      await _spaceRef(spaceId).delete();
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
      await _spaceRef(spaceId).collection('members').doc(memberId).delete();
      await _decrementInviteCount(space);
    });
  }

  @override
  Future<SpaceRecord?> spaceById(String spaceId) async {
    if (!isConfigured) return null;
    final snap = await _spaceRef(spaceId).get();
    if (!snap.exists) return null;
    return _spaceFrom(snap);
  }

  @override
  Future<SpaceRecord?> spaceByInviteCode(String code) async {
    if (!isConfigured) return null;
    final needle = code.trim();
    if (needle.isEmpty) return null;
    final invite = await _invites.doc(needle).get();
    final data = invite.data();
    final fromInvite = data == null ? null : spaceRecordFromInvite(data);
    if (fromInvite != null) return fromInvite;
    final spaceId = data?['spaceId'] as String?;
    if (spaceId == null || spaceId.isEmpty) return null;
    return spaceById(spaceId);
  }

  @override
  Future<List<SpaceMember>> members(String spaceId) async {
    if (!isConfigured) return const [];
    final snap = await _spaceRef(spaceId).collection('members').get();
    final people = [for (final doc in snap.docs) _memberFrom(spaceId, doc)];
    await _repairInviteIfSparse(spaceId, people.length);
    return people;
  }

  @override
  Future<void> setJoinFields(String spaceId, List<SpaceJoinField> fields) {
    return _guard(() async {
      final normalized = normalizeSpaceJoinFields(fields);
      final encoded = [for (final field in normalized) field.toJson()];
      await _spaceRef(spaceId).update({'joinFields': encoded});
      await _patchInvite(spaceId, {'joinFields': encoded});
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
      await _spaceRef(spaceId).update(patch);
      await _patchInvite(spaceId, patch);
    });
  }

  @override
  Future<bool> ownerBillingSubscribed() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || !isConfigured) return false;
    try {
      final snap = await _db.collection('ownerBilling').doc(uid).get();
      return snap.data()?['subscribed'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> setOwnerBilling({required bool subscribed}) {
    return _guard(() async {
      final uid = _auth.currentUser?.uid;
      if (uid == null || !isConfigured) return;
      await _db.collection('ownerBilling').doc(uid).set({
        'subscribed': subscribed,
      });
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
      await _spaceRef(event.spaceId).collection('events').doc(event.id).set({
        'spaceId': event.spaceId,
        'authorId': event.authorId,
        'start': Timestamp.fromDate(event.start.toUtc()),
        'end': Timestamp.fromDate(event.end.toUtc()),
        'title': event.title,
        'updatedAt': Timestamp.fromDate(event.updatedAt.toUtc()),
        'payload': event.payload,
      });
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
      await _spaceRef(spaceId).collection('events').doc(eventId).delete();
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
    final snap = await _spaceRef(spaceId)
        .collection('events')
        .where(
          'start',
          isGreaterThanOrEqualTo: Timestamp.fromDate(
            start.subtract(const Duration(days: 2)).toUtc(),
          ),
        )
        .where('start', isLessThan: Timestamp.fromDate(end.toUtc()))
        .get();
    return [
      for (final doc in snap.docs)
        if (eventOverlapsSyncWindow(
          start: _asDate(doc.data()['start']) ?? start,
          end: _asDate(doc.data()['end']) ?? end,
          window: window,
        ))
          _eventFrom(spaceId, doc),
    ];
  }

  @override
  Future<void> setServices(String spaceId, List<SpaceService> services) {
    return _guard(() async {
      final col = _spaceRef(spaceId).collection('services');
      final existing = await col.get();
      final batch = _db.batch();
      for (final doc in existing.docs) {
        batch.delete(doc.reference);
      }
      for (final service in services) {
        batch.set(col.doc(service.id), spaceServiceFields(service));
      }
      if (services.isNotEmpty) {
        batch.update(_spaceRef(spaceId), {'bookingOpen': true});
      }
      await batch.commit();
    });
  }

  @override
  Future<List<SpaceService>> services(String spaceId) async {
    if (!isConfigured) return const [];
    final snap = await _spaceRef(spaceId).collection('services').get();
    return [
      for (final doc in snap.docs)
        spaceServiceFromFields(id: doc.id, fields: doc.data()),
    ];
  }

  @override
  Future<void> setWorkWindows(String spaceId, List<SpaceWorkWindow> windows) {
    return _guard(() async {
      final col = _spaceRef(spaceId).collection('windows');
      final existing = await col.get();
      final batch = _db.batch();
      for (final doc in existing.docs) {
        batch.delete(doc.reference);
      }
      for (final window in windows) {
        batch.set(col.doc(window.id), spaceWorkWindowFields(window));
      }
      await batch.commit();
    });
  }

  @override
  Future<List<SpaceWorkWindow>> workWindows(String spaceId) async {
    if (!isConfigured) return const [];
    final snap = await _spaceRef(spaceId).collection('windows').get();
    return [
      for (final doc in snap.docs)
        spaceWorkWindowFromFields(id: doc.id, fields: doc.data()),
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
        uid: _auth.currentUser?.uid,
        open: () => setSpaceFlags(spaceId, bookingOpen: true),
      );
      final uid = _auth.currentUser!.uid;
      final slotKey = spaceSlotLockId(start: start, serviceId: serviceId);
      final locks = _spaceRef(spaceId).collection('slotLocks');
      final serviceRef = _spaceRef(
        spaceId,
      ).collection('services').doc(serviceId);
      final requestRef = _spaceRef(spaceId).collection('requests').doc();
      final bookingId = 'event-from-session-${requestRef.id}';
      final eventRef = _spaceRef(spaceId).collection('events').doc(bookingId);
      final title = memberDisplayName(fields);
      await _db.runTransaction((tx) async {
        final serviceSnap = await tx.get(serviceRef);
        final service = serviceSnap.exists
            ? spaceServiceFromFields(
                id: serviceSnap.id,
                fields: serviceSnap.data()!,
              )
            : null;
        final capacity = bookingSlotCapacityOf(service);
        final lockPayload = {
          'requestId': requestRef.id,
          'serviceId': serviceId,
          'start': Timestamp.fromDate(start.toUtc()),
          'end': Timestamp.fromDate(end.toUtc()),
        };
        if (capacity <= 1) {
          final lockRef = locks.doc(slotKey);
          final lock = await tx.get(lockRef);
          if (lock.exists) throw StateError('slot taken');
          tx.set(lockRef, lockPayload);
        } else {
          DocumentReference<Map<String, dynamic>>? free;
          for (var seat = 0; seat < capacity; seat++) {
            final ref = locks.doc(
              spaceSlotSeatLockId(
                start: start,
                serviceId: serviceId,
                seat: seat,
              ),
            );
            final snap = await tx.get(ref);
            if (!snap.exists) {
              free = ref;
              break;
            }
          }
          if (free == null) throw StateError('slot taken');
          tx.set(free, lockPayload);
        }
        tx.set(requestRef, {
          'spaceId': spaceId,
          'serviceId': serviceId,
          'start': Timestamp.fromDate(start.toUtc()),
          'end': Timestamp.fromDate(end.toUtc()),
          'memberId': uid,
          'fields': fields,
          'status': SpaceRequestStatus.confirmed.name,
        });
        tx.set(eventRef, {
          'spaceId': spaceId,
          'authorId': uid,
          'start': Timestamp.fromDate(start.toUtc()),
          'end': Timestamp.fromDate(end.toUtc()),
          'title': title,
          'updatedAt': Timestamp.fromDate(DateTime.now().toUtc()),
          'payload': spaceBookingEventPayload(
            title: title,
            requestId: requestRef.id,
            fields: fields,
            schema: service?.formFields ?? const [],
          ),
        });
      });
      _push.add(
        SpacePush(
          spaceId: spaceId,
          title: title,
          body: 'booking',
          eventId: bookingId,
        ),
      );
      return SpaceBookingRequest(
        id: requestRef.id,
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
    final snap = await _spaceRef(spaceId).collection('requests').get();
    return [for (final doc in snap.docs) _requestFrom(spaceId, doc)];
  }

  @override
  Future<void> decideRequest({
    required String spaceId,
    required String requestId,
    required SpaceRequestStatus status,
  }) {
    return _guard(() async {
      await _spaceRef(
        spaceId,
      ).collection('requests').doc(requestId).update({'status': status.name});
    });
  }

  @override
  Future<void> cancelBooking({
    required String spaceId,
    required String requestId,
  }) {
    return _guard(() async {
      final requestRef = _spaceRef(
        spaceId,
      ).collection('requests').doc(requestId);
      final eventRef = _spaceRef(
        spaceId,
      ).collection('events').doc(AppEvent.bookingEventId(requestId));
      await _db.runTransaction((tx) async {
        final snap = await tx.get(requestRef);
        if (!snap.exists) return;
        final data = snap.data()!;
        final serviceId = data['serviceId'] as String? ?? '';
        final start = _asDate(data['start']) ?? DateTime.now();
        final locks = _spaceRef(spaceId).collection('slotLocks');
        final serviceSnap = await tx.get(
          _spaceRef(spaceId).collection('services').doc(serviceId),
        );
        final service = serviceSnap.exists
            ? spaceServiceFromFields(
                id: serviceSnap.id,
                fields: serviceSnap.data()!,
              )
            : null;
        final classic = await tx.get(
          locks.doc(spaceSlotLockId(start: start, serviceId: serviceId)),
        );
        final seatSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
        for (var seat = 0; seat < bookingLockSeatScanCount(service); seat++) {
          seatSnaps.add(
            await tx.get(
              locks.doc(
                spaceSlotSeatLockId(
                  start: start,
                  serviceId: serviceId,
                  seat: seat,
                ),
              ),
            ),
          );
        }
        tx.update(requestRef, {'status': SpaceRequestStatus.rejected.name});
        tx.delete(eventRef);
        if (classic.exists) tx.delete(classic.reference);
        for (final seatSnap in seatSnaps) {
          if (seatSnap.data()?['requestId'] == requestId) {
            tx.delete(seatSnap.reference);
          }
        }
      });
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
      final requestRef = _spaceRef(
        spaceId,
      ).collection('requests').doc(requestId);
      final eventRef = _spaceRef(
        spaceId,
      ).collection('events').doc(AppEvent.bookingEventId(requestId));
      await _db.runTransaction((tx) async {
        final snap = await tx.get(requestRef);
        if (!snap.exists) throw StateError('request not found');
        final data = snap.data()!;
        final serviceId = data['serviceId'] as String? ?? '';
        final oldStart = _asDate(data['start']) ?? start;
        final oldKey = spaceSlotLockId(start: oldStart, serviceId: serviceId);
        final newKey = spaceSlotLockId(start: start, serviceId: serviceId);
        final locks = _spaceRef(spaceId).collection('slotLocks');
        final serviceSnap = await tx.get(
          _spaceRef(spaceId).collection('services').doc(serviceId),
        );
        final service = serviceSnap.exists
            ? spaceServiceFromFields(
                id: serviceSnap.id,
                fields: serviceSnap.data()!,
              )
            : null;
        final capacity = bookingSlotCapacityOf(service);
        final eventSnap = await tx.get(eventRef);
        final lockPayload = {
          'requestId': requestId,
          'serviceId': serviceId,
          'start': Timestamp.fromDate(start.toUtc()),
          'end': Timestamp.fromDate(end.toUtc()),
        };
        if (capacity <= 1) {
          if (oldKey != newKey) {
            final newLock = locks.doc(newKey);
            final taken = await tx.get(newLock);
            if (taken.exists) throw StateError('slot taken');
            tx.delete(locks.doc(oldKey));
            tx.set(newLock, lockPayload);
          } else {
            tx.set(locks.doc(oldKey), lockPayload, SetOptions(merge: true));
          }
        } else {
          DocumentSnapshot<Map<String, dynamic>>? owned;
          for (var seat = 0; seat < bookingLockSeatScanCount(service); seat++) {
            final snapSeat = await tx.get(
              locks.doc(
                spaceSlotSeatLockId(
                  start: oldStart,
                  serviceId: serviceId,
                  seat: seat,
                ),
              ),
            );
            if (snapSeat.data()?['requestId'] == requestId) owned = snapSeat;
          }
          if (oldKey != newKey) {
            DocumentReference<Map<String, dynamic>>? free;
            for (var seat = 0; seat < capacity; seat++) {
              final ref = locks.doc(
                spaceSlotSeatLockId(
                  start: start,
                  serviceId: serviceId,
                  seat: seat,
                ),
              );
              final snapSeat = await tx.get(ref);
              if (!snapSeat.exists) {
                free = ref;
                break;
              }
            }
            if (free == null) throw StateError('slot taken');
            if (owned != null) tx.delete(owned.reference);
            tx.delete(locks.doc(oldKey));
            tx.set(free, lockPayload);
          }
        }
        tx.update(requestRef, {
          'start': Timestamp.fromDate(start.toUtc()),
          'end': Timestamp.fromDate(end.toUtc()),
        });
        final eventData = eventSnap.data() ?? const <String, dynamic>{};
        final payload = eventData['payload'] is Map
            ? Map<String, dynamic>.from(eventData['payload'] as Map)
            : <String, dynamic>{};
        payload['start'] = start.toUtc().toIso8601String();
        payload['end'] = end.toUtc().toIso8601String();
        tx.set(eventRef, {
          'spaceId': spaceId,
          'authorId': eventData['authorId'] ?? data['memberId'] ?? '',
          'start': Timestamp.fromDate(start.toUtc()),
          'end': Timestamp.fromDate(end.toUtc()),
          'title': eventData['title'] ?? '',
          'updatedAt': Timestamp.fromDate(DateTime.now().toUtc()),
          'payload': payload,
        }, SetOptions(merge: true));
      });
    });
  }

  @override
  Future<void> registerPushToken(
    String token, {
    Iterable<String> spaceIds = const [],
  }) async {
    _pushToken = token;
    final uid = _auth.currentUser?.uid;
    if (uid == null || !isConfigured) return;
    final known = spaceIds.where((id) => id.isNotEmpty).toSet();
    if (known.isNotEmpty) {
      for (final spaceId in known) {
        final member = _spaceRef(spaceId).collection('members').doc(uid);
        final snap = await member.get();
        if (snap.exists) {
          await member.set({'fcmToken': token}, SetOptions(merge: true));
        }
      }
      return;
    }
    final memberships = await _db
        .collectionGroup('members')
        .where(FieldPath.documentId, isEqualTo: uid)
        .get();
    for (final doc in memberships.docs) {
      await doc.reference.set({'fcmToken': token}, SetOptions(merge: true));
    }
  }

  @override
  Stream<void> watchSpace(String spaceId) {
    if (!isConfigured) return const Stream.empty();
    final space = _spaceRef(spaceId);
    return Stream<void>.multi((listener) {
      void ping() => listener.add(null);
      final subs = [
        space.snapshots().listen((_) => ping()),
        space.collection('events').snapshots().listen((_) => ping()),
        space.collection('requests').snapshots().listen((_) => ping()),
        space.collection('services').snapshots().listen((_) => ping()),
        space.collection('windows').snapshots().listen((_) => ping()),
        space.collection('members').snapshots().listen((_) => ping()),
        space.collection('plans').snapshots().listen((_) => ping()),
      ];
      listener
        ..onPause = () {
          for (final sub in subs) {
            sub.pause();
          }
        }
        ..onResume = () {
          for (final sub in subs) {
            sub.resume();
          }
        }
        ..onCancel = () async {
          for (final sub in subs) {
            await sub.cancel();
          }
        };
    });
  }

  RemoteEventLock _eventLockFrom(String eventId, Map<String, dynamic> data) {
    return RemoteEventLock(
      eventId: eventId,
      deviceId: '${data['deviceId'] ?? ''}',
      uid: '${data['uid'] ?? ''}',
      expiresAt: _asDate(data['expiresAt']) ?? eventLockReleasedAt(),
    );
  }

  @override
  Future<RemoteEventLock?> acquireEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
    Duration ttl = eventLockTtl,
  }) {
    return _guard(() async {
      final uid = _auth.currentUser?.uid;
      if (uid == null || uid.isEmpty) return null;
      final ref = _spaceRef(spaceId).collection('eventLocks').doc(eventId);
      return _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final now = DateTime.now().toUtc();
        RemoteEventLock? current;
        if (snap.exists) {
          current = _eventLockFrom(eventId, snap.data() ?? const {});
        }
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
        tx.set(ref, {
          'eventId': eventId,
          'deviceId': deviceId,
          'uid': uid,
          'expiresAt': Timestamp.fromDate(lock.expiresAt),
        });
        return lock;
      });
    });
  }

  @override
  Future<void> releaseEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
  }) {
    return _guard(() async {
      final ref = _spaceRef(spaceId).collection('eventLocks').doc(eventId);
      await _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) return;
        final current = _eventLockFrom(eventId, snap.data() ?? const {});
        if (current.deviceId != deviceId) return;
        tx.set(ref, {
          'eventId': eventId,
          'deviceId': current.deviceId,
          'uid': current.uid,
          'expiresAt': Timestamp.fromDate(eventLockReleasedAt()),
        }, SetOptions(merge: true));
      });
    });
  }

  @override
  Future<List<RemoteEventLock>> listEventLocks(String spaceId) {
    return _guard(() async {
      if (!isConfigured) return const <RemoteEventLock>[];
      final snap = await _spaceRef(spaceId).collection('eventLocks').get();
      return [for (final doc in snap.docs) _eventLockFrom(doc.id, doc.data())];
    });
  }

  @override
  Stream<void> watchEventLocks(String spaceId) {
    if (!isConfigured) return const Stream.empty();
    return _spaceRef(spaceId).collection('eventLocks').snapshots().map((_) {});
  }

  @override
  Future<GroupPlan> createGroupPlan({
    required String spaceId,
    required String title,
    required List<PlanSlot> slots,
  }) {
    return _guard(() async {
      await signInOwner();
      final planRef = _spaceRef(spaceId).collection('plans').doc();
      final token = planRef.id.replaceAll('-', '').substring(0, 12);
      final plan = GroupPlan(
        id: planRef.id,
        profileId: spaceId,
        token: token,
        title: title.trim().isEmpty ? 'Plan' : title.trim(),
        slots: slots,
        votes: const [],
        status: GroupPlanStatus.open,
      );
      final batch = _db.batch();
      batch.set(planRef, groupPlanToSpaceFields(plan));
      batch.set(
        _db.collection('planInvites').doc(token),
        planInviteFields(plan),
      );
      await batch.commit();
      return plan;
    });
  }

  @override
  Future<GroupPlan?> getPlanByToken(String token) async {
    if (!isConfigured) return null;
    final needle = token.trim();
    final invite = await _db.collection('planInvites').doc(needle).get();
    final data = invite.data();
    final spaceId = data?['spaceId'] as String?;
    final planId = data?['planId'] as String?;
    if (data == null || spaceId == null || planId == null) return null;
    final votes = await invite.reference.collection('votes').get();
    return groupPlanFromSpaceFields(
      id: planId,
      spaceId: spaceId,
      data: data,
      votes: [
        for (final doc in votes.docs) planVoteFromFields(doc.id, doc.data()),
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
      final voteRef = _db
          .collection('planInvites')
          .doc(token.trim())
          .collection('votes')
          .doc();
      final vote = PlanVote(
        id: voteRef.id,
        participantName: participantName.trim().isEmpty
            ? memberDisplayName(const {})
            : participantName.trim(),
        slotIds: slotIds,
        createdAt: DateTime.now().toUtc(),
      );
      await voteRef.set({
        'participantName': vote.participantName,
        'slotIds': vote.slotIds,
        'createdAt': vote.createdAt.toIso8601String(),
      });
      return plan.copyWith(votes: [...plan.votes, vote]);
    });
  }

  Future<void> _patchInvite(String spaceId, Map<String, dynamic> patch) async {
    if (patch.isEmpty) return;
    final space = await spaceById(spaceId);
    if (space == null || space.inviteCode.isEmpty) return;
    await _invites.doc(space.inviteCode).update(patch);
  }

  Future<void> _decrementInviteCount(SpaceRecord space) async {
    if (space.inviteCode.isEmpty) return;
    final snap = await _invites.doc(space.inviteCode).get();
    final count = inviteMemberCount(snap.data());
    if (count == null || count <= 1) return;
    await _invites.doc(space.inviteCode).update({'memberCount': count - 1});
  }

  Future<void> _repairInviteIfSparse(String spaceId, int memberCount) async {
    try {
      final uid = _auth.currentUser?.uid;
      final space = await spaceById(spaceId);
      if (space == null || uid == null || space.ownerId != uid) return;
      if (space.inviteCode.isEmpty) return;
      final ref = _invites.doc(space.inviteCode);
      final data = (await ref.get()).data();
      if (data == null) return;
      if (data['name'] is String && inviteMemberCount(data) != null) return;
      await ref.set(
        spaceInviteFieldsFromRecord(
          space,
          memberCount: inviteMemberCount(data) ?? memberCount,
        ),
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  SpaceRecord _spaceFrom(DocumentSnapshot<Map<String, dynamic>> snap) {
    final data = snap.data() ?? const <String, dynamic>{};
    final kind = profileKindFromName(
      data['kind'] as String?,
      fallback: ProfileKind.collaborative,
    );
    final rawFields = data['joinFields'];
    return SpaceRecord(
      id: snap.id,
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

  SpaceMember _memberFrom(
    String spaceId,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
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

  SpaceEventRecord _eventFrom(
    String spaceId,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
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

  SpaceBookingRequest _requestFrom(
    String spaceId,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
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

  DateTime? _asDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
