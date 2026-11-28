import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/cloud/memory_space_cloud.dart';
import 'package:almanac/cloud/space_sync_pending.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/data/remote/event_lock_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AppEvent _event({
  required String id,
  required String spaceId,
  CalendarEntrySource? source,
}) {
  final start = DateTime(2026, 11, 22, 18);
  return AppEvent(
    id: id,
    dateTimeRange: DateTimeRange(
      start: start,
      end: start.add(const Duration(hours: 1)),
    ),
    title: 'школа',
    startTime: '18:00',
    endTime: '19:00',
    color: Colors.blue,
    contextProfileId: spaceId,
    explicitEntrySource: source,
  );
}

void main() {
  test('second device cannot take a live lock', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final taken = await cloud.acquireEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'phone',
    );
    expect(taken?.deviceId, 'phone');
    cloud.becomeNewUser();
    final denied = await cloud.acquireEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'tablet',
    );
    expect(denied, isNull);
  });

  test('same device can refresh and release lets the other take it', () async {
    var clock = DateTime.utc(2026, 11, 22, 18);
    final cloud = MemorySpaceCloud(now: () => clock);
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final first = await cloud.acquireEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'phone',
      ttl: const Duration(seconds: 90),
    );
    expect(first, isNotNull);
    final refresh = await cloud.acquireEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'phone',
      ttl: const Duration(seconds: 90),
    );
    expect(refresh?.deviceId, 'phone');
    await cloud.releaseEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'tablet',
    );
    expect(
      await cloud.acquireEventLock(
        spaceId: space.id,
        eventId: 'school',
        deviceId: 'tablet',
      ),
      isNull,
    );
    await cloud.releaseEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'phone',
    );
    final afterRelease = await cloud.acquireEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'tablet',
    );
    expect(afterRelease?.deviceId, 'tablet');
  });

  test('expired lock can be stolen', () async {
    var clock = DateTime.utc(2026, 11, 22, 18);
    final cloud = MemorySpaceCloud(now: () => clock);
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    await cloud.acquireEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'phone',
      ttl: const Duration(seconds: 90),
    );
    clock = clock.add(const Duration(seconds: 91));
    cloud.becomeNewUser();
    final stolen = await cloud.acquireEventLock(
      spaceId: space.id,
      eventId: 'school',
      deviceId: 'tablet',
    );
    expect(stolen?.deviceId, 'tablet');
  });

  test('EventLockService skip personal, offer, and offline', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final family = _event(id: 'school', spaceId: space.id);
    final offer = _event(
      id: 'offer',
      spaceId: space.id,
      source: CalendarEntrySource.bookingOffer,
    );
    final personal = _event(id: 'mine', spaceId: 'me');
    final events = <String, AppEvent>{
      family.id: family,
      offer.id: offer,
      personal.id: personal,
    };
    final service = EventLockService(
      cloud: cloud,
      deviceId: () => 'phone',
      remoteReady: () => true,
      findEvent: (id) => events[id],
      profileKind: (id) =>
          id == space.id ? ProfileKind.collaborative : ProfileKind.personal,
      lockSpaceIds: () => [space.id],
    );
    expect((await service.acquire(family.id)).acquired, isTrue);
    expect((await service.acquire(family.id)).skipped, isFalse);
    expect(shouldLockSpaceEvent(
      profileKind: ProfileKind.collaborative,
      event: offer,
    ), isFalse);
    expect((await service.acquire(offer.id)).skipped, isTrue);
    expect((await service.acquire(personal.id)).skipped, isTrue);

    final offline = EventLockService(
      cloud: cloud,
      deviceId: () => 'phone',
      remoteReady: () => false,
      findEvent: (id) => events[id],
      profileKind: (_) => ProfileKind.collaborative,
      lockSpaceIds: () => [space.id],
    );
    expect((await offline.acquire(family.id)).skipped, isTrue);
  });

  test('other member sees isLockedByOther after list', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final event = _event(id: 'school', spaceId: space.id);
    final mom = EventLockService(
      cloud: cloud,
      deviceId: () => 'mom-phone',
      remoteReady: () => true,
      findEvent: (_) => event,
      profileKind: (_) => ProfileKind.collaborative,
      lockSpaceIds: () => [space.id],
    );
    final dad = EventLockService(
      cloud: cloud,
      deviceId: () => 'dad-phone',
      remoteReady: () => true,
      findEvent: (_) => event,
      profileKind: (_) => ProfileKind.collaborative,
      lockSpaceIds: () => [space.id],
    );
    expect((await mom.acquire(event.id)).acquired, isTrue);
    await dad.refreshActive();
    expect(dad.isLockedByOther(event.id), isTrue);
    expect((await dad.acquire(event.id)).acquired, isFalse);
    await mom.release(event.id);
    await dad.refreshActive();
    expect(dad.isLockedByOther(event.id), isFalse);
    expect((await dad.acquire(event.id)).acquired, isTrue);
  });

  test('heartbeat of own lock does not notify other-lock listeners', () async {
    var clock = DateTime.utc(2026, 11, 22, 18);
    final cloud = MemorySpaceCloud(now: () => clock);
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final event = _event(id: 'school', spaceId: space.id);
    var bumps = 0;
    final service = EventLockService(
      cloud: cloud,
      deviceId: () => 'phone',
      remoteReady: () => true,
      findEvent: (_) => event,
      profileKind: (_) => ProfileKind.collaborative,
      lockSpaceIds: () => [space.id],
      onOtherLocksChanged: () => bumps++,
      now: () => clock,
      heartbeat: const Duration(milliseconds: 20),
    );
    expect((await service.acquire(event.id)).acquired, isTrue);
    await service.refreshActive();
    final before = bumps;
    clock = clock.add(const Duration(seconds: 30));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bumps, before);
    service.dispose();
  });

  test('network error on acquire is skip not busy', () async {
    final service = EventLockService(
      cloud: _ThrowingCloud(),
      deviceId: () => 'phone',
      remoteReady: () => true,
      findEvent: (_) => _event(id: 'school', spaceId: 'space'),
      profileKind: (_) => ProfileKind.collaborative,
      lockSpaceIds: () => const ['space'],
    );
    final result = await service.acquire('school');
    expect(result.skipped, isTrue);
    expect(result.acquired, isTrue);
  });
}

class _ThrowingCloud extends MemorySpaceCloud {
  @override
  Future<RemoteEventLock?> acquireEventLock({
    required String spaceId,
    required String eventId,
    required String deviceId,
    Duration ttl = eventLockTtl,
  }) async {
    throw Exception('permission-denied');
  }
}
