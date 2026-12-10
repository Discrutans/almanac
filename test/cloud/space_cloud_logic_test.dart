import 'package:almanac/calendar/calendar_types.dart';
import 'package:almanac/cloud/cloud_features.dart';
import 'package:almanac/cloud/firebase_bootstrap.dart';
import 'package:almanac/cloud/firebase_project_config.dart';
import 'package:almanac/cloud/memory_space_cloud.dart';
import 'package:almanac/cloud/space_booking_slots.dart';
import 'package:almanac/cloud/space_cloud.dart';
import 'package:almanac/cloud/space_invite.dart';
import 'package:almanac/cloud/space_photo_upload.dart';
import 'package:almanac/cloud/space_quota.dart';
import 'package:almanac/cloud/space_sync_service.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/platform/session_types.dart';
import 'package:almanac/data/events/event_overlap.dart';
import 'package:almanac/data/events/event_repository.dart';
import 'package:almanac/data/profiles/context_profile.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:almanac/platform/group_plan_types.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('invite without project has no api key', () {
    final raw = encodeSpaceInvite(
      const SpaceInvite(code: 'abc123', name: 'Семья'),
    );
    expect(raw, contains('almanac://space'));
    expect(raw.toLowerCase(), isNot(contains('apikey')));
    expect(raw.toLowerCase(), isNot(contains('api_key')));
    final parsed = parseSpaceInvite(Uri.parse(raw));
    expect(parsed?.code, 'abc123');
    expect(parsed?.name, 'Семья');
    expect(parsed?.hasProject, isFalse);
  });

  test('invite link does not copy the ambient project key', () {
    setFirebaseProjectConfigForTest(
      const FirebaseProjectConfig(apiKey: 'AmbientKey', projectId: 'ambient'),
    );
    addTearDown(() => setFirebaseProjectConfigForTest(null));
    final raw = encodeSpaceInvite(
      const SpaceInvite(code: 'abc123', name: 'Семья'),
    );
    expect(raw.toLowerCase(), isNot(contains('apikey')));
    expect(raw, isNot(contains('AmbientKey')));
    expect(raw, isNot(contains('ambient')));
  });

  test('invite round-trip keeps apiKey and projectId', () {
    final raw = encodeSpaceInvite(
      const SpaceInvite(
        code: 'abc123',
        name: 'Семья',
        apiKey: 'AIzaTest',
        projectId: 'almanac-prod',
      ),
    );
    expect(raw, contains('apiKey=AIzaTest'));
    expect(raw, contains('projectId=almanac-prod'));
    expect(raw.toLowerCase(), isNot(contains('googleclientid')));
    final parsed = parseSpaceInvite(Uri.parse(raw));
    expect(parsed?.apiKey, 'AIzaTest');
    expect(parsed?.projectId, 'almanac-prod');
    expect(
      parseSpaceInviteText(
        'almanac://space?code=abc123&kind=collaborative&apiKey=AIzaTest&projectId=almanac-prod',
      )?.projectId,
      'almanac-prod',
    );
  });

  test('invite text parser accepts broken name spaces and a bare code', () {
    final encoded = encodeSpaceInvite(
      const SpaceInvite(code: 'home12abcd', name: 'Общий календарь'),
    );
    expect(parseSpaceInviteText(encoded)?.code, 'home12abcd');
    expect(
      parseSpaceInviteText(
        'almanac://space?code=home12abcd&kind=collaborative&name=Общий календарь',
      )?.code,
      'home12abcd',
    );
    expect(parseSpaceInviteText('home12abcd')?.code, 'home12abcd');
    expect(parseSpaceInviteText('https://example.com'), isNull);
  });

  test('member display name is never Guest', () {
    expect(memberDisplayName({'name': 'Папа'}), 'Папа');
    expect(memberDisplayName({'имя': 'Мама'}), 'Мама');
    expect(memberDisplayName(const {}), isNot('Guest'));
    expect(memberDisplayName(const {}), isNot('Гость'));
  });

  test('second member joins with name from creator fields', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    await cloud.setJoinFields(space.id, const [
      SpaceJoinField(id: 'name', label: 'Имя'),
    ]);
    await expectLater(() async {
      cloud.becomeNewUser();
      await cloud.joinSpace(inviteCode: space.inviteCode, fields: const {});
    }(), throwsA(isA<ArgumentError>()));
    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    final people = await cloud.members(space.id);
    expect(people.map((m) => m.displayName), containsAll(['Мария', 'Папа']));
    expect(people.any((m) => m.displayName == 'Guest'), isFalse);
    expect(people.any((m) => m.displayName == 'Дом'), isFalse);
  });

  test(
    'owner name is not the space title and extras stay after name',
    () async {
      final cloud = MemorySpaceCloud();
      final space = await cloud.createSpace(
        name: 'Дом',
        kind: ProfileKind.collaborative,
        ownerName: 'Мария',
        joinFields: const [
          SpaceJoinField(id: 'phone', label: 'Телефон'),
          SpaceJoinField(id: 'name', label: 'Имя'),
        ],
      );
      expect(space.joinFields.first.id, kSpaceJoinNameFieldId);
      expect(extraSpaceJoinFields(space.joinFields).map((f) => f.id), [
        'phone',
      ]);
      final owner = (await cloud.members(space.id)).single;
      expect(owner.displayName, 'Мария');
      cloud.becomeNewUser();
      await cloud.joinSpace(
        inviteCode: space.inviteCode,
        fields: const {'name': 'Папа', 'phone': '123'},
      );
      final dad = (await cloud.members(
        space.id,
      )).firstWhere((member) => member.role == ProfileRole.member);
      expect(dad.displayName, 'Папа');
      final extras = memberExtraVisibleFields(
        member: dad,
        schema: space.joinFields,
      );
      expect(extras, hasLength(1));
      expect(extras.single.key, 'Телефон');
      expect(extras.single.value, '123');
      expect(
        memberExtraVisibleFields(member: owner, schema: space.joinFields),
        isEmpty,
      );
    },
  );

  test('owner can remove a member and delete the space', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    final memberId = cloud.currentUserId!;
    cloud.becomeUser(space.ownerId);
    await cloud.removeMember(spaceId: space.id, memberId: memberId);
    final left = await cloud.members(space.id);
    expect(left.map((m) => m.id), isNot(contains(memberId)));
    await expectLater(
      cloud.removeMember(spaceId: space.id, memberId: space.ownerId),
      throwsStateError,
    );
    await cloud.deleteSpace(space.id);
    expect(await cloud.spaceById(space.id), isNull);
    expect(await cloud.spaceByInviteCode(space.inviteCode), isNull);
  });

  test('bookSlot allows a second service at the same hour', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
    );
    await cloud.setServices(space.id, const [
      SpaceService(id: 'cut', title: 'Стрижка', durationMinutes: 60),
      SpaceService(id: 'color', title: 'Окрашивание', durationMinutes: 90),
    ]);
    final start = DateTime(2026, 11, 18, 10);
    await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 'cut',
      start: start,
      end: start.add(const Duration(hours: 1)),
      fields: const {'name': 'Анна'},
    );
    final second = await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 'color',
      start: start,
      end: start.add(const Duration(minutes: 90)),
      fields: const {'name': 'Ольга'},
    );
    expect(second.serviceId, 'color');
    expect(await cloud.requests(space.id), hasLength(2));
  });

  test('bookSlot rejects overlapping times', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    await cloud.setServices(space.id, const [
      SpaceService(id: 's1', title: 'Съёмка', durationMinutes: 60),
    ]);
    final start = DateTime(2026, 11, 18, 10);
    final end = start.add(const Duration(hours: 1));
    await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Клиент'},
    );
    await expectLater(
      cloud.bookSlot(
        spaceId: space.id,
        serviceId: 's1',
        start: start,
        end: end,
        fields: const {'name': 'Другой'},
      ),
      throwsA(isA<StateError>()),
    );
    expect(cloud.pushLog, isNotEmpty);
  });

  test('cancelBooking frees the slot for a new booking', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    await cloud.setServices(space.id, const [
      SpaceService(id: 's1', title: 'Съёмка', durationMinutes: 60),
    ]);
    final start = DateTime(2026, 11, 18, 10);
    final end = start.add(const Duration(hours: 1));
    final first = await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Клиент'},
    );
    await cloud.cancelBooking(spaceId: space.id, requestId: first.id);
    final second = await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Другой'},
    );
    expect(second.status, SpaceRequestStatus.confirmed);
    final events = await cloud.eventsInWindow(
      spaceId: space.id,
      start: DateTime(2026, 11, 1),
      end: DateTime(2026, 12, 1),
    );
    expect(events, hasLength(1));
    expect(events.single.title, 'Другой');
    expect(events.single.id, AppEvent.bookingEventId(second.id));
  });

  test('quota stops writes and keeps prior data', () async {
    final cloud = MemorySpaceCloud(maxWrites: 1);
    await cloud.createSpace(name: 'A', kind: ProfileKind.collaborative);
    await expectLater(
      cloud.createSpace(name: 'B', kind: ProfileKind.collaborative),
      throwsA(isA<SpaceQuotaExceeded>()),
    );
    expect(cloud.quotaExceeded, isTrue);
    expect(isSpaceQuotaError(const SpaceQuotaExceeded()), isTrue);
  });

  test('photos upload only when requested and subscribed', () {
    expect(
      shouldUploadSpacePhoto(userRequested: false, subscribed: true),
      isFalse,
    );
    expect(shouldUploadSpacePhoto(userRequested: true), isFalse);
    expect(
      shouldUploadSpacePhoto(userRequested: true, subscribed: true),
      isTrue,
    );
  });

  test('free slots skip occupied hours', () {
    final start = DateTime(2026, 11, 18);
    final slots = expandSpaceFreeSlots(
      services: const [
        SpaceService(id: 's', title: 'Час', durationMinutes: 60),
      ],
      windows: const [
        SpaceWorkWindow(
          id: 'w',
          weekday: DateTime.wednesday,
          startMinutes: 10 * 60,
          endMinutes: 12 * 60,
        ),
      ],
      requests: [
        SpaceBookingRequest(
          id: 'r',
          spaceId: 'x',
          serviceId: 's',
          start: DateTime(2026, 11, 18, 10),
          end: DateTime(2026, 11, 18, 11),
          memberId: 'm',
          fields: const {'name': 'Клиент'},
          status: SpaceRequestStatus.confirmed,
        ),
      ],
      rangeStart: start,
      rangeEnd: start.add(const Duration(days: 1)),
    );
    expect(slots, hasLength(1));
    expect(slots.single.start.hour, 11);
  });

  test('dated windows open only that calendar day', () {
    final day = DateTime(2026, 12, 3);
    const services = [SpaceService(id: 's', title: 'Час', durationMinutes: 60)];
    final windows = [
      SpaceWorkWindow(
        id: 'w',
        weekday: 0,
        day: day,
        startMinutes: 10 * 60,
        endMinutes: 11 * 60,
      ),
    ];
    final onDay = expandSpaceFreeSlots(
      services: services,
      windows: windows,
      requests: const [],
      rangeStart: day,
      rangeEnd: day.add(const Duration(days: 1)),
    );
    expect(onDay, hasLength(1));
    expect(onDay.single.start, DateTime(2026, 12, 3, 10));

    final nextWeek = expandSpaceFreeSlots(
      services: services,
      windows: windows,
      requests: const [],
      rangeStart: day.add(const Duration(days: 7)),
      rangeEnd: day.add(const Duration(days: 8)),
    );
    expect(nextWeek, isEmpty);
  });

  test('dated window json round-trips through memory cloud', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
    );
    await cloud.setWorkWindows(space.id, [
      SpaceWorkWindow(
        id: 'w1',
        weekday: 0,
        day: DateTime(2026, 12, 3),
        startMinutes: 600,
        endMinutes: 720,
      ),
    ]);
    final loaded = await cloud.workWindows(space.id);
    expect(loaded, hasLength(1));
    expect(loaded.single.weekday, 0);
    expect(spaceWindowDayKey(loaded.single.day!), DateTime(2026, 12, 3));
  });

  test('cycle 5/2 opens slots only on work days', () {
    final start = DateTime(2026, 11, 26);
    final service = SpaceService(
      id: 's',
      title: 'Час',
      durationMinutes: 60,
      cycleStartDate: start,
      workDays: 5,
      restDays: 2,
      slotStarts: const [10 * 60],
    );
    final work = expandSpaceFreeSlots(
      services: [service],
      windows: const [],
      requests: const [],
      rangeStart: start,
      rangeEnd: DateTime(2026, 11, 27),
    );
    expect(work, hasLength(1));
    expect(work.single.start, DateTime(2026, 11, 26, 10));

    final rest = expandSpaceFreeSlots(
      services: [service],
      windows: const [],
      requests: const [],
      rangeStart: DateTime(2026, 12, 1),
      rangeEnd: DateTime(2026, 12, 2),
    );
    expect(rest, isEmpty);
  });

  test('paused starts both stay free and overlapping starts are rejected', () {
    expect(
      bookingStartsOverlap(
        starts: [10 * 60, 11 * 60 + 15],
        durationMinutes: 60,
      ),
      isFalse,
    );
    expect(
      bookingStartsOverlap(
        starts: [10 * 60, 10 * 60 + 30],
        durationMinutes: 60,
      ),
      isTrue,
    );
    final service = SpaceService(
      id: 's',
      title: 'Час',
      durationMinutes: 60,
      pauseMinutes: 15,
      cycleStartDate: DateTime(2026, 11, 26),
      workDays: 5,
      restDays: 2,
      slotStarts: const [10 * 60, 11 * 60 + 15],
    );
    final slots = expandSpaceFreeSlots(
      services: [service],
      windows: const [],
      requests: const [],
      rangeStart: DateTime(2026, 11, 26),
      rangeEnd: DateTime(2026, 11, 27),
    );
    expect(slots, hasLength(2));
    expect(slots.first.start.hour, 10);
    expect(slots.last.start, DateTime(2026, 11, 26, 11, 15));
  });

  test('slot capacity 2 hides the slot after two bookings', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
    );
    final service = SpaceService(
      id: 's1',
      title: 'Группа',
      durationMinutes: 60,
      slotCapacity: 2,
      cycleStartDate: DateTime(2026, 11, 26),
      workDays: 5,
      restDays: 2,
      slotStarts: const [10 * 60],
    );
    await cloud.setServices(space.id, [service]);
    final start = DateTime(2026, 11, 26, 10);
    final end = DateTime(2026, 11, 26, 11);
    await cloud.bookSlot(
      spaceId: space.id,
      serviceId: service.id,
      start: start,
      end: end,
      fields: const {'name': 'А'},
    );
    await cloud.bookSlot(
      spaceId: space.id,
      serviceId: service.id,
      start: start,
      end: end,
      fields: const {'name': 'Б'},
    );
    await expectLater(
      cloud.bookSlot(
        spaceId: space.id,
        serviceId: service.id,
        start: start,
        end: end,
        fields: const {'name': 'В'},
      ),
      throwsA(isA<StateError>()),
    );
    final free = expandSpaceFreeSlots(
      services: [service],
      windows: const [],
      requests: await cloud.requests(space.id),
      rangeStart: DateTime(2026, 11, 26),
      rangeEnd: DateTime(2026, 11, 27),
    );
    expect(free, isEmpty);
  });

  test('service cycle and form fields survive memory snapshot', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Салон',
      kind: ProfileKind.booking,
    );
    await cloud.setServices(space.id, [
      SpaceService(
        id: 's1',
        title: 'Стрижка',
        durationMinutes: 60,
        pauseMinutes: 15,
        slotCapacity: 2,
        cycleStartDate: DateTime(2026, 11, 26),
        workDays: 5,
        restDays: 2,
        slotStarts: const [10 * 60, 11 * 60 + 15],
        formFields: const [
          SessionFormField(id: 'name', label: 'Имя'),
          SessionFormField(
            id: 'cut',
            label: 'Стрижка',
            kind: SessionFormFieldKind.select,
            options: ['короткая 1200', 'длинная 1000'],
          ),
        ],
      ),
    ]);
    await cloud.setWorkWindows(space.id, const []);
    final restored = MemorySpaceCloud()..restoreFromJson(cloud.toJson());
    final loaded = await restored.services(space.id);
    expect(loaded, hasLength(1));
    expect(loaded.single.workDays, 5);
    expect(loaded.single.slotStarts, [10 * 60, 11 * 60 + 15]);
    expect(loaded.single.formFields.last.options, [
      'короткая 1200',
      'длинная 1000',
    ]);
    expect(await restored.workWindows(space.id), isEmpty);
  });

  test('window with weekday 0 and no day does not expand', () {
    final slots = expandSpaceFreeSlots(
      services: const [
        SpaceService(id: 's', title: 'Час', durationMinutes: 60),
      ],
      windows: const [
        SpaceWorkWindow(
          id: 'w',
          weekday: 0,
          startMinutes: 10 * 60,
          endMinutes: 12 * 60,
        ),
      ],
      requests: const [],
      rangeStart: DateTime(2026, 11, 18),
      rangeEnd: DateTime(2026, 11, 25),
    );
    expect(slots, isEmpty);
  });

  test('validateJoinFields requires creator schema', () {
    expect(
      () => validateJoinFields(
        schema: const [SpaceJoinField(id: 'name', label: 'Имя')],
        fields: const {},
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      validateJoinFields(
        schema: const [SpaceJoinField(id: 'name', label: 'Имя')],
        fields: const {'name': 'Анна'},
      ),
      {'name': 'Анна'},
    );
  });

  test('shared event title and push survive a second device pull', () async {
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
    final event = AppEvent(
      id: 'school',
      dateTimeRange: DateTimeRange(
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'школа 18:00',
      startTime: '18:00',
      endTime: '19:00',
      color: Colors.blue,
    );
    final hostEvents = InMemoryEventRepository(seedDemoData: false);
    hostEvents.ensureProfile(space.id);
    hostEvents.addEvent(profileId: space.id, event: event);
    await SpaceSyncService(
      cloud: cloud,
      events: hostEvents,
    ).pushEvent(profile: profile, event: event, onQuota: () {});

    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    final guestEvents = InMemoryEventRepository(seedDemoData: false);
    await SpaceSyncService(
      cloud: cloud,
      events: guestEvents,
    ).pullSpace(profile, now: DateTime(2026, 11, 17));
    final pulled = guestEvents.getMasterEvents(profileId: space.id);
    expect(pulled.single.title, 'школа 18:00');
    expect(cloud.pushLog.map((item) => item.title), contains('школа 18:00'));
  });

  test('overlap warning keeps both titled events', () {
    final school = AppEvent(
      id: 'a',
      dateTimeRange: DateTimeRange(
        start: DateTime(2026, 11, 17, 18),
        end: DateTime(2026, 11, 17, 19),
      ),
      title: 'школа 18:00',
      startTime: '18:00',
      endTime: '19:00',
      color: Colors.blue,
    );
    expect(
      hasEventConflict(
        candidateStart: DateTime(2026, 11, 17, 18, 30),
        candidateEnd: DateTime(2026, 11, 17, 19, 30),
        existingEvents: [school],
      ),
      isTrue,
    );
    expect(school.title, isNot('занято'));
  });

  test('personal events stay off the cloud', () async {
    final cloud = MemorySpaceCloud();
    final profile = const ContextProfile(id: 'me', name: 'Я');
    final start = DateTime(2026, 11, 17, 10);
    final event = AppEvent(
      id: 'local',
      dateTimeRange: DateTimeRange(
        start: start,
        end: start.add(const Duration(hours: 1)),
      ),
      title: 'врач',
      startTime: '10:00',
      endTime: '11:00',
      color: Colors.green,
    );
    await SpaceSyncService(
      cloud: cloud,
      events: InMemoryEventRepository(seedDemoData: false),
    ).pushEvent(profile: profile, event: event, onQuota: () {});
    expect(cloud.pushLog, isEmpty);
  });

  test(
    'booked slot is stored as a titled master event for reminders',
    () async {
      final cloud = MemorySpaceCloud();
      final space = await cloud.createSpace(
        name: 'Студия',
        kind: ProfileKind.booking,
      );
      await cloud.setServices(space.id, const [
        SpaceService(
          id: 's1',
          title: 'Час',
          durationMinutes: 60,
          formFields: [SessionFormField(id: 'name', label: 'Имя')],
        ),
      ]);
      final start = DateTime(2026, 11, 18, 11);
      final request = await cloud.bookSlot(
        spaceId: space.id,
        serviceId: 's1',
        start: start,
        end: start.add(const Duration(hours: 1)),
        fields: const {'name': 'Клиент'},
      );
      final repo = InMemoryEventRepository(seedDemoData: false);
      SpaceSyncService(cloud: cloud, events: repo).persistBooking(
        spaceId: space.id,
        request: request,
        formFields: const [SessionFormField(id: 'name', label: 'Имя')],
      );
      final stored = repo.getMasterEvents(profileId: space.id).single;
      expect(stored.title, 'Клиент');
      expect(stored.notes, 'Имя: Клиент');
      expect(stored.reminderMinutesBefore, 15);
      expect(stored.id, AppEvent.bookingEventId(request.id));
      final pulled = await cloud.eventsInWindow(
        spaceId: space.id,
        start: DateTime(2026, 11, 1),
        end: DateTime(2026, 12, 1),
      );
      expect(pulled.map((item) => item.title), contains('Клиент'));
      expect(pulled.single.payload['notes'], 'Имя: Клиент');
    },
  );

  test('local space survives restart snapshot', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Семья',
      kind: ProfileKind.collaborative,
    );
    await cloud.setServices(space.id, const [
      SpaceService(id: 's1', title: 'Час', durationMinutes: 60),
    ]);
    final restored = MemorySpaceCloud()..restoreFromJson(cloud.toJson());
    final loaded = await restored.spaceById(space.id);
    expect(loaded?.name, 'Семья');
    expect(loaded?.inviteCode, space.inviteCode);
    expect((await restored.services(space.id)).single.title, 'Час');
  });

  test('adopted profile keeps a stable invite after a cold start', () async {
    final cloud = MemorySpaceCloud();
    cloud.adoptProfile(
      id: 'space-home',
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final first = await cloud.spaceById('space-home');
    final again = MemorySpaceCloud();
    again.adoptProfile(
      id: 'space-home',
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final second = await again.spaceById('space-home');
    expect(first?.inviteCode, second?.inviteCode);
    expect(first?.inviteCode, isNotEmpty);
  });

  test('fourth join without rosterOpen needs subscription', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    for (final name in ['Папа', 'Мама']) {
      cloud.becomeNewUser();
      await cloud.joinSpace(
        inviteCode: space.inviteCode,
        fields: {'name': name},
      );
    }
    cloud.becomeNewUser();
    await expectLater(
      cloud.joinSpace(
        inviteCode: space.inviteCode,
        fields: const {'name': 'Сын'},
      ),
      throwsA(isA<SpaceSubscriptionNeeded>()),
    );
    await cloud.setSpaceFlags(space.id, rosterOpen: true);
    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Сын'},
    );
    expect((await cloud.members(space.id)).length, 4);
  });

  test('saving a service opens booking on a family space', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    expect((await cloud.spaceById(space.id))!.bookingOpen, isFalse);
    await cloud.setServices(space.id, const [
      SpaceService(id: 's1', title: 'Час', durationMinutes: 60),
    ]);
    expect((await cloud.spaceById(space.id))!.bookingOpen, isTrue);
  });

  test('family owner bookSlot opens a closed space', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    await cloud.setServices(space.id, const [
      SpaceService(id: 's1', title: 'Игры', durationMinutes: 60),
    ]);
    await cloud.setSpaceFlags(space.id, bookingOpen: false);
    final request = await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: DateTime(2026, 11, 18, 10),
      end: DateTime(2026, 11, 18, 11),
      fields: const {'name': 'Клиент'},
    );
    expect(request.status, SpaceRequestStatus.confirmed);
    expect((await cloud.spaceById(space.id))!.bookingOpen, isTrue);
  });

  test('owner bookSlot opens a closed space', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    await cloud.setServices(space.id, const [
      SpaceService(id: 's1', title: 'Час', durationMinutes: 60),
    ]);
    await cloud.setSpaceFlags(space.id, bookingOpen: false);
    final request = await cloud.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: DateTime(2026, 11, 18, 10),
      end: DateTime(2026, 11, 18, 11),
      fields: const {'name': 'Клиент'},
    );
    expect(request.serviceId, 's1');
    expect((await cloud.spaceById(space.id))!.bookingOpen, isTrue);
  });

  test('bookSlot without bookingOpen is rejected', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    await cloud.setSpaceFlags(space.id, bookingOpen: false);
    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Гость'},
    );
    await expectLater(
      cloud.bookSlot(
        spaceId: space.id,
        serviceId: 's1',
        start: DateTime(2026, 11, 18, 10),
        end: DateTime(2026, 11, 18, 11),
        fields: const {'name': 'Клиент'},
      ),
      throwsA(isA<SpaceSubscriptionNeeded>()),
    );
  });

  test('group plan vote does not join the space', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final plan = await cloud.createGroupPlan(
      spaceId: space.id,
      title: 'Ужин',
      slots: [
        PlanSlot(
          id: 's1',
          start: DateTime(2026, 11, 22, 18),
          end: DateTime(2026, 11, 22, 19),
        ),
      ],
    );
    cloud.becomeNewUser();
    final voted = await cloud.castVote(
      token: plan.token,
      participantName: 'Сосед',
      slotIds: const ['s1'],
    );
    expect(voted.votes.single.participantName, 'Сосед');
    expect((await cloud.members(space.id)).length, 1);
  });

  test('view-only members cannot upsert events', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    await cloud.setSpaceFlags(space.id, membersViewOnly: true);
    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Сын'},
    );
    final record = SpaceEventRecord(
      id: 'evt-1',
      spaceId: space.id,
      authorId: 'son',
      start: DateTime.utc(2026, 11, 24, 10),
      end: DateTime.utc(2026, 11, 24, 11),
      title: 'Встреча',
      updatedAt: DateTime.utc(2026, 11, 24),
    );
    await expectLater(cloud.upsertEvent(record), throwsStateError);
    await expectLater(
      cloud.deleteEvent(spaceId: space.id, eventId: record.id),
      throwsStateError,
    );
    cloud.becomeUser(space.ownerId);
    await cloud.upsertEvent(record);
    await cloud.deleteEvent(spaceId: space.id, eventId: record.id);
  });

  test(
    'booking members cannot upsert events but can book and cancel',
    () async {
      final cloud = MemorySpaceCloud();
      final space = await cloud.createSpace(
        name: 'Салон',
        kind: ProfileKind.booking,
      );
      await cloud.setServices(space.id, const [
        SpaceService(id: 's1', title: 'Стрижка', durationMinutes: 60),
      ]);
      cloud.becomeNewUser();
      await cloud.joinSpace(
        inviteCode: space.inviteCode,
        fields: const {'name': 'Гость'},
      );
      final record = SpaceEventRecord(
        id: 'evt-guest',
        spaceId: space.id,
        authorId: 'guest',
        start: DateTime.utc(2026, 11, 24, 10),
        end: DateTime.utc(2026, 11, 24, 11),
        title: 'Чужое',
        updatedAt: DateTime.utc(2026, 11, 24),
      );
      await expectLater(cloud.upsertEvent(record), throwsStateError);
      final start = DateTime(2026, 11, 24, 12);
      final request = await cloud.bookSlot(
        spaceId: space.id,
        serviceId: 's1',
        start: start,
        end: start.add(const Duration(hours: 1)),
        fields: const {'name': 'Гость'},
      );
      expect(request.status, SpaceRequestStatus.confirmed);
      await cloud.cancelBooking(spaceId: space.id, requestId: request.id);
      final events = await cloud.eventsInWindow(
        spaceId: space.id,
        start: DateTime(2026, 11, 1),
        end: DateTime(2026, 12, 1),
      );
      expect(events, isEmpty);
    },
  );

  test('second join of the same member does not rewrite fields', () async {
    final cloud = MemorySpaceCloud();
    final space = await cloud.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    cloud.becomeNewUser();
    final uid = cloud.currentUserId!;
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Другой'},
    );
    expect(cloud.currentUserId, uid);
    final people = await cloud.members(space.id);
    expect(people.where((member) => member.id == uid), hasLength(1));
    expect(people.firstWhere((member) => member.id == uid).displayName, 'Папа');
  });
}
