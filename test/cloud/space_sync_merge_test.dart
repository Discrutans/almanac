import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/calendar/event_time_interval.dart';
import 'package:almanac/cloud/memory_space_cloud.dart';
import 'package:almanac/cloud/space_author.dart';
import 'package:almanac/cloud/space_sync_pending.dart';
import 'package:almanac/cloud/space_sync_service.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/data/events/event_repository.dart';
import 'package:almanac/data/local/local_data_codec.dart';
import 'package:almanac/data/local/local_data_store.dart';
import 'package:almanac/data/profiles/context_profile.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AppEvent _event({
  required String id,
  required DateTime start,
  String title = 'школа',
  String? authorId,
}) {
  return AppEvent(
    id: id,
    dateTimeRange: DateTimeRange(
      start: start,
      end: start.add(const Duration(hours: 1)),
    ),
    title: title,
    startTime: '18:00',
    endTime: '19:00',
    color: Colors.blue,
    authorId: authorId,
  );
}

void main() {
  test('push without authorId does not attribute the current user', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final event = _event(id: 'legacy', start: start);
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: event);
    await SpaceSyncService(
      cloud: cloud,
      events: host,
    ).pushEvent(profile: profile, event: event, onQuota: () {});
    final remote = await cloud.eventsInWindow(
      spaceId: space.id,
      start: DateTime(2026, 11, 1),
      end: DateTime(2026, 12, 1),
    );
    expect(remote.single.authorId, isEmpty);
    expect(remote.single.authorId, isNot(cloud.currentUserId));
  });

  test('pull keeps local checklist if remote omitted the body', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    const items = [ChecklistItem(id: 'milk', title: 'Молоко')];
    final local = AppEvent(
      id: 'list-1',
      dateTimeRange: DateTimeRange(
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'Покупки',
      startTime: '18:00',
      endTime: '19:00',
      color: Colors.blue,
      kind: CalendarEntryKind.checklist,
      checklist: items,
      authorId: 'mom',
    );
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: local);
    await cloud.upsertEvent(
      SpaceEventRecord(
        id: 'list-1',
        spaceId: space.id,
        authorId: 'mom',
        start: start.toUtc(),
        end: start.add(const Duration(hours: 1)).toUtc(),
        title: 'Покупки',
        updatedAt: DateTime.now().toUtc(),
        payload: const {
          'title': 'Покупки',
          'kind': 'checklist',
          'authorId': 'mom',
        },
      ),
    );
    await SpaceSyncService(
      cloud: cloud,
      events: host,
    ).pullSpace(profile, now: DateTime(2026, 11, 17));
    expect(host.getMasterEvents(profileId: space.id).single.checklist, items);
  });

  test('push then pull carries checklist body to the other member', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    const items = [
      ChecklistItem(
        id: 'buy',
        title: 'Купить',
        children: [ChecklistItem(id: 'bread', title: 'Хлеб')],
      ),
    ];
    final created = AppEvent(
      id: 'list-2',
      dateTimeRange: DateTimeRange(
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'Дела',
      startTime: '18:00',
      endTime: '19:00',
      color: Colors.blue,
      kind: CalendarEntryKind.checklist,
      checklist: items,
      authorId: 'mom',
    );
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: created);
    await SpaceSyncService(
      cloud: cloud,
      events: host,
    ).pushEvent(profile: profile, event: created, onQuota: () {});

    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    final guest = InMemoryEventRepository(seedDemoData: false);
    await SpaceSyncService(
      cloud: cloud,
      events: guest,
    ).pullSpace(profile, now: DateTime(2026, 11, 17));
    final pulled = guest.getMasterEvents(profileId: space.id).single;
    expect(pulled.kind, CalendarEntryKind.checklist);
    expect(pulled.checklist, hasLength(1));
    expect(pulled.checklist.single.title, 'Купить');
    expect(pulled.checklist.single.children.single.title, 'Хлеб');
  });

  test('pull keeps local kanban column if remote omitted it', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final local = _event(
      id: 'card',
      start: start,
      authorId: 'mom',
    ).copyWith(boardStatus: EventBoardStatus.doing, boardSortIndex: 1);
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: local);
    await cloud.upsertEvent(
      SpaceEventRecord(
        id: 'card',
        spaceId: space.id,
        authorId: 'mom',
        start: start.toUtc(),
        end: start.add(const Duration(hours: 1)).toUtc(),
        title: 'школа',
        updatedAt: DateTime.now().toUtc(),
        payload: const {'title': 'школа', 'authorId': 'mom'},
      ),
    );
    await SpaceSyncService(
      cloud: cloud,
      events: host,
    ).pullSpace(profile, now: DateTime(2026, 11, 17));
    final pulled = host.getMasterEvents(profileId: space.id).single;
    expect(pulled.boardStatus, EventBoardStatus.doing);
    expect(pulled.boardSortIndex, 1);
  });

  test('push then pull carries kanban column to the other member', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final created = _event(
      id: 'card-2',
      start: start,
      authorId: 'mom',
    ).copyWith(boardStatus: EventBoardStatus.done, boardSortIndex: 3);
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: created);
    await SpaceSyncService(
      cloud: cloud,
      events: host,
    ).pushEvent(profile: profile, event: created, onQuota: () {});

    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    final guest = InMemoryEventRepository(seedDemoData: false);
    await SpaceSyncService(
      cloud: cloud,
      events: guest,
    ).pullSpace(profile, now: DateTime(2026, 11, 17));
    final pulled = guest.getMasterEvents(profileId: space.id).single;
    expect(pulled.boardStatus, EventBoardStatus.done);
    expect(pulled.boardSortIndex, 3);
  });

  test(
    'pull keeps local recurrence and finance if remote omitted them',
    () async {
      final cloud = MemorySpaceCloud();
      final space = await cloud.createSpace(
        name: 'Дом',
        kind: ProfileKind.collaborative,
        ownerName: 'Мария',
      );
      final profile = ContextProfile(
        id: space.id,
        name: space.name,
        kind: ProfileKind.collaborative,
      );
      final start = DateTime(2026, 11, 17, 18);
      final local = _event(id: 'series', start: start, authorId: 'mom')
          .copyWith(
            rrule: 'FREQ=WEEKLY;BYDAY=TU',
            seriesId: 'series',
            incomeAmount: 1200,
            isGift: true,
          );
      final host = InMemoryEventRepository(seedDemoData: false);
      host.ensureProfile(space.id);
      host.addEvent(profileId: space.id, event: local);
      await cloud.upsertEvent(
        SpaceEventRecord(
          id: 'series',
          spaceId: space.id,
          authorId: 'mom',
          start: start.toUtc(),
          end: start.add(const Duration(hours: 1)).toUtc(),
          title: 'школа',
          updatedAt: DateTime.now().toUtc(),
          payload: const {'title': 'школа', 'authorId': 'mom'},
        ),
      );
      await SpaceSyncService(
        cloud: cloud,
        events: host,
      ).pullSpace(profile, now: DateTime(2026, 11, 17));
      final pulled = host.getMasterEvents(profileId: space.id).single;
      expect(pulled.rrule, 'FREQ=WEEKLY;BYDAY=TU');
      expect(pulled.seriesId, 'series');
      expect(pulled.incomeAmount, 1200);
      expect(pulled.isGift, isTrue);
    },
  );

  test(
    'push then pull carries recurrence and finance to the other member',
    () async {
      final cloud = MemorySpaceCloud();
      final space = await cloud.createSpace(
        name: 'Дом',
        kind: ProfileKind.collaborative,
        ownerName: 'Мария',
      );
      final profile = ContextProfile(
        id: space.id,
        name: space.name,
        kind: ProfileKind.collaborative,
      );
      final start = DateTime(2026, 11, 17, 18);
      final created = _event(id: 'gift-1', start: start, authorId: 'mom')
          .copyWith(
            rrule: 'FREQ=DAILY;INTERVAL=1',
            seriesId: 'gift-1',
            incomeAmount: 800,
            isGift: true,
          );
      final host = InMemoryEventRepository(seedDemoData: false);
      host.ensureProfile(space.id);
      host.addEvent(profileId: space.id, event: created);
      await SpaceSyncService(
        cloud: cloud,
        events: host,
      ).pushEvent(profile: profile, event: created, onQuota: () {});

      cloud.becomeNewUser();
      await cloud.joinSpace(
        inviteCode: space.inviteCode,
        fields: const {'name': 'Папа'},
      );
      final guest = InMemoryEventRepository(seedDemoData: false);
      await SpaceSyncService(
        cloud: cloud,
        events: guest,
      ).pullSpace(profile, now: DateTime(2026, 11, 17));
      final pulled = guest.getMasterEvents(profileId: space.id).single;
      expect(pulled.rrule, 'FREQ=DAILY;INTERVAL=1');
      expect(pulled.seriesId, 'gift-1');
      expect(pulled.incomeAmount, 800);
      expect(pulled.isGift, isTrue);
    },
  );

  test('pull keeps local author name if remote omitted it', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final local = _event(
      id: 'school',
      start: start,
      authorId: 'mom',
    ).copyWith(authorDisplayName: 'Мама');
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: local);
    await cloud.upsertEvent(
      SpaceEventRecord(
        id: 'school',
        spaceId: space.id,
        authorId: 'mom',
        start: start.toUtc(),
        end: start.add(const Duration(hours: 1)).toUtc(),
        title: 'школа',
        updatedAt: DateTime.now().toUtc(),
        payload: const {'title': 'школа', 'authorId': 'mom'},
      ),
    );
    await SpaceSyncService(
      cloud: cloud,
      events: host,
    ).pullSpace(profile, now: DateTime(2026, 11, 17));
    expect(
      host.getMasterEvents(profileId: space.id).single.authorDisplayName,
      'Мама',
    );
  });

  test('edit is pulled by the other member and keeps authorId', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final created = _event(id: 'school', start: start, authorId: 'mom');
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: created);
    final sync = SpaceSyncService(cloud: cloud, events: host);
    await sync.pushEvent(profile: profile, event: created, onQuota: () {});
    final edited = created.copyWith(title: 'кружок');
    host.updateEvent(profileId: space.id, event: created, updatedEvent: edited);
    await sync.pushEvent(profile: profile, event: edited, onQuota: () {});

    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    final guest = InMemoryEventRepository(seedDemoData: false);
    await SpaceSyncService(
      cloud: cloud,
      events: guest,
    ).pullSpace(profile, now: DateTime(2026, 11, 17));
    expect(guest.getMasterEvents(profileId: space.id).single.title, 'кружок');
    expect(guest.getMasterEvents(profileId: space.id).single.authorId, 'mom');
  });

  test('delete is not resurrected by pull', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final event = _event(id: 'school', start: start);
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: event);
    final pending = SpaceSyncPending();
    final sync = SpaceSyncService(cloud: cloud, events: host, pending: pending);
    await sync.pushEvent(profile: profile, event: event, onQuota: () {});
    host.deleteEvent(profileId: space.id, eventId: event.id);
    await sync.deleteRemote(
      spaceId: space.id,
      eventId: event.id,
      onQuota: () {},
    );
    await sync.pullSpace(profile, now: DateTime(2026, 11, 17));
    expect(host.getMasterEvents(profileId: space.id), isEmpty);
    expect(pending.tombstones, isEmpty);
  });

  test('tombstone blocks pull while remote still has the event', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final event = _event(id: 'school', start: start);
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: event);
    final pending = SpaceSyncPending();
    final sync = SpaceSyncService(cloud: cloud, events: host, pending: pending);
    await sync.pushEvent(profile: profile, event: event, onQuota: () {});
    host.deleteEvent(profileId: space.id, eventId: event.id);
    pending.dirty.remove(event.id);
    pending.tombstones[event.id] = space.id;
    await sync.pullSpace(profile, now: DateTime(2026, 11, 17));
    expect(host.getMasterEvents(profileId: space.id), isEmpty);
    expect(pending.tombstones.containsKey(event.id), isTrue);
  });

  test('dirty local edit survives pull of an older remote', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final event = _event(id: 'school', start: start, title: 'старое');
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: event);
    final pending = SpaceSyncPending();
    final sync = SpaceSyncService(cloud: cloud, events: host, pending: pending);
    await sync.pushEvent(profile: profile, event: event, onQuota: () {});
    final edited = event.copyWith(title: 'новое');
    host.updateEvent(profileId: space.id, event: event, updatedEvent: edited);
    pending.dirty[event.id] = SpaceSyncDirtyEntry(
      spaceId: space.id,
      pushedAt: DateTime.now().toUtc().add(const Duration(seconds: 1)),
    );
    await sync.pullSpace(profile, now: DateTime(2026, 11, 17));
    expect(host.getMasterEvents(profileId: space.id).single.title, 'новое');
  });

  test('flush pending then another user sees the edit', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final family = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    const personal = ContextProfile(id: 'me', name: 'Я');
    final start = DateTime(2026, 11, 17, 18);
    final event = _event(id: 'school', start: start, title: 'черновик');
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: event);
    final pending = SpaceSyncPending();
    pending.dirty[event.id] = SpaceSyncDirtyEntry(
      spaceId: space.id,
      pushedAt: DateTime.now().toUtc(),
    );
    final sync = SpaceSyncService(cloud: cloud, events: host, pending: pending);
    await sync.flushPending(profiles: [personal, family], onQuota: () {});

    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    final guest = InMemoryEventRepository(seedDemoData: false);
    await SpaceSyncService(
      cloud: cloud,
      events: guest,
    ).pullSpace(family, now: DateTime(2026, 11, 17));
    expect(guest.getMasterEvents(profileId: space.id).single.title, 'черновик');
  });

  test('failed flush keeps the local edit and reports the error', () async {
    final cloud = _DenyUpsertCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final family = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    final start = DateTime(2026, 11, 17, 18);
    final event = _event(id: 'school', start: start, title: 'черновик');
    final host = InMemoryEventRepository(seedDemoData: false);
    host.ensureProfile(space.id);
    host.addEvent(profileId: space.id, event: event);
    final pending = SpaceSyncPending();
    pending.dirty[event.id] = SpaceSyncDirtyEntry(
      spaceId: space.id,
      pushedAt: DateTime.now().toUtc(),
    );
    final sync = SpaceSyncService(cloud: cloud, events: host, pending: pending);
    await expectLater(
      sync.flushPending(profiles: [family], onQuota: () {}),
      throwsA(isA<StateError>()),
    );
    expect(pending.dirty.containsKey(event.id), isTrue);
    expect(host.getMasterEvents(profileId: space.id).single.title, 'черновик');
    expect(
      await cloud.eventsInWindow(
        spaceId: space.id,
        start: start.subtract(const Duration(days: 1)),
        end: start.add(const Duration(days: 1)),
      ),
      isEmpty,
    );
  });

  test('personal calendar is not written to the cloud', () async {
    final cloud = MemorySpaceCloud();
    const profile = ContextProfile(id: 'me', name: 'Я');
    final start = DateTime(2026, 11, 17, 10);
    await SpaceSyncService(
      cloud: cloud,
      events: InMemoryEventRepository(seedDemoData: false),
    ).pushEvent(
      profile: profile,
      event: _event(id: 'local', start: start, title: 'врач'),
      onQuota: () {},
    );
    expect(cloud.pushLog, isEmpty);
  });

  test('pullSpace opens booking after services were already saved', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    await cloud.setServices(space.id, const [
      SpaceService(id: 's1', title: 'Игры', durationMinutes: 60),
    ]);
    await cloud.setSpaceFlags(space.id, bookingOpen: false);
    final ownerId = cloud.currentUserId!;
    final profile = ContextProfile(
      id: space.id,
      name: space.name,
      kind: ProfileKind.collaborative,
    );
    await SpaceSyncService(
      cloud: cloud,
      events: InMemoryEventRepository(seedDemoData: false),
    ).pullSpace(profile);
    expect((await cloud.spaceById(space.id))!.bookingOpen, isTrue);

    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Гость'},
    );
    final booked = await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: DateTime(2026, 11, 18, 10),
      end: DateTime(2026, 11, 18, 11),
      fields: const {'name': 'Гость'},
    );
    expect(booked.status, SpaceRequestStatus.confirmed);
    expect(booked.memberId, isNot(ownerId));
  });

  test('rescheduleBooking frees the old slot', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    await cloud.setServices(space.id, const [
      SpaceService(id: 's1', title: 'Съёмка', durationMinutes: 60),
    ]);
    final start = DateTime(2026, 11, 18, 10);
    final moved = DateTime(2026, 11, 18, 12);
    final end = start.add(const Duration(hours: 1));
    final first = await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Клиент'},
    );
    await cloud.rescheduleBooking(
      spaceId: space.id,
      requestId: first.id,
      start: moved,
      end: moved.add(const Duration(hours: 1)),
    );
    final again = await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Другой'},
    );
    expect(again.status, SpaceRequestStatus.confirmed);
    await expectLater(
      cloud.bookSlot(
        spaceId: space.id,
        serviceId: 's1',
        start: moved,
        end: moved.add(const Duration(hours: 1)),
        fields: const {'name': 'Третий'},
      ),
      throwsA(isA<StateError>()),
    );
    final requests = await cloud.requests(space.id);
    final movedRequest = requests.firstWhere((item) => item.id == first.id);
    expect(movedRequest.start, moved);
    expect(movedRequest.memberId, first.memberId);
  });

  test('local snapshot keeps dirty and tombstone maps', () {
    final snapshot = LocalDataSnapshot(
      profiles: const [ContextProfile(id: 'home', name: 'Семья')],
      activeProfileId: 'home',
      visibleProfileIds: {'home'},
      eventsByProfile: const {},
      schedulesByProfile: const {},
      templatesByProfile: const {},
      requestsByProfile: const {},
      spaceDirtyEvents: {
        'e1': SpaceSyncDirtyEntry(
          spaceId: 'home',
          pushedAt: DateTime.utc(2026, 11, 17, 12),
        ),
      },
      spaceDeletedEvents: const {'gone': 'home'},
    );
    final restored = LocalDataSnapshot.fromJson(snapshot.toJson());
    expect(restored.spaceDirtyEvents['e1']?.spaceId, 'home');
    expect(restored.spaceDeletedEvents, {'gone': 'home'});
  });

  test(
    'store hook marks family edits dirty without touching personal',
    () async {
      final store = await LocalDataStore.openInMemory(seedDemoData: false);
      store.profileRepository.createProfile(
        id: 'home',
        name: 'Семья',
        kind: ProfileKind.collaborative,
      );
      store.eventRepository.ensureProfile('home');
      final start = DateTime(2026, 11, 17, 18);
      store.eventRepository.addEvent(
        profileId: 'home',
        event: _event(id: 'school', start: start),
      );
      expect(store.spaceDirtyEvents['school']?.spaceId, 'home');
      store.eventRepository.addEvent(
        profileId: 'default',
        event: _event(id: 'mine', start: start),
      );
      expect(store.spaceDirtyEvents.containsKey('mine'), isFalse);
    },
  );

  test('merge keeps local extras if payload omitted the keys', () {
    final start = DateTime(2026, 11, 17, 18);
    final local = _event(id: 'school', start: start, authorId: 'mom').copyWith(
      extraIntervals: const [
        EventTimeInterval(startTime: '12:00', endTime: '13:00'),
      ],
      notes: 'keep',
      reminderMinutesBefore: 15,
      pomodoroEnabled: true,
      kind: CalendarEntryKind.note,
    );
    final merged = mergePulledSpaceEvent(
      remote: _event(id: 'school', start: start, authorId: 'mom'),
      local: local,
      payload: const {'title': 'школа', 'authorId': 'mom'},
    );
    expect(merged.extraIntervals, const [
      EventTimeInterval(startTime: '12:00', endTime: '13:00'),
    ]);
    expect(merged.notes, 'keep');
    expect(merged.reminderMinutesBefore, 15);
    expect(merged.pomodoroEnabled, isTrue);
    expect(merged.kind, CalendarEntryKind.note);
  });

  test('merge clears extraIntervals when payload sends an empty list', () {
    final start = DateTime(2026, 11, 17, 18);
    final local = _event(id: 'school', start: start, authorId: 'mom').copyWith(
      extraIntervals: const [
        EventTimeInterval(startTime: '12:00', endTime: '13:00'),
      ],
    );
    final merged = mergePulledSpaceEvent(
      remote: _event(id: 'school', start: start, authorId: 'mom'),
      local: local,
      payload: const {
        'title': 'школа',
        'authorId': 'mom',
        'extraIntervals': <Map<String, dynamic>>[],
      },
    );
    expect(merged.extraIntervals, isEmpty);
  });
}

class _DenyUpsertCloud extends MemorySpaceCloud {
  @override
  Future<void> upsertEvent(SpaceEventRecord event) async {
    throw StateError('cloud write failed');
  }
}
