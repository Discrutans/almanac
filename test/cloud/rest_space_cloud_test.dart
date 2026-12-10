import 'package:almanac/cloud/firebase_project_config.dart';
import 'package:almanac/cloud/firebase_rest_gateway.dart';
import 'package:almanac/cloud/firestore_rest_codec.dart';
import 'package:almanac/cloud/google_desktop_auth.dart';
import 'package:almanac/cloud/rest_space_cloud.dart';
import 'package:almanac/cloud/space_cloud_select.dart';
import 'package:almanac/cloud/space_quota.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_firebase_rest.dart';

void main() {
  const config = FirebaseProjectConfig(
    apiKey: 'test-key',
    projectId: 'demo-project',
  );

  RestSpaceCloud cloud(FakeFirebaseRest fake, {int ids = 0}) {
    var n = ids;
    return RestSpaceCloud(
      config: config,
      httpClient: fake.client,
      authStore: MemoryRestAuthStore(),
      googleIdToken: () async => 'google-id-token',
      newId: () => 'spaceid${n++}xxxxab',
      pollInterval: const Duration(milliseconds: 5),
    );
  }

  test('transport prefers native, then REST, then memory', () {
    expect(
      selectSpaceCloudTransport(nativeReady: true, restConfigured: true),
      SpaceCloudTransport.native,
    );
    expect(
      selectSpaceCloudTransport(nativeReady: false, restConfigured: true),
      SpaceCloudTransport.rest,
    );
    expect(
      selectSpaceCloudTransport(nativeReady: false, restConfigured: false),
      SpaceCloudTransport.memory,
    );
  });

  test('parses flutterfire options dart and client json', () {
    final fromDart = parseFirebaseOptionsDart('''
      static const FirebaseOptions windows = FirebaseOptions(
        apiKey: 'AIzaWin',
        appId: '1:1:windows:abc',
        messagingSenderId: '99',
        projectId: 'almanac-prod',
        authDomain: 'almanac-prod.firebaseapp.com',
        storageBucket: 'almanac-prod.appspot.com',
      );
    ''');
    expect(fromDart?.apiKey, 'AIzaWin');
    expect(fromDart?.projectId, 'almanac-prod');
    expect(fromDart?.appId, '1:1:windows:abc');

    final fromJson = FirebaseProjectConfig.tryParse('''
      {"apiKey":"AIzaJson","projectId":"almanac-prod","googleClientId":"desk.apps.googleusercontent.com"}
    ''');
    expect(fromJson?.googleClientId, 'desk.apps.googleusercontent.com');
    expect(fromJson?.isUsable, isTrue);
  });

  test('invite lookup returns the space', () async {
    final fake = FakeFirebaseRest();
    final rest = cloud(fake);
    final space = await rest.createSpace(
      name: 'Семья',
      kind: ProfileKind.collaborative,
    );
    final found = await rest.spaceByInviteCode(space.inviteCode);
    expect(found?.id, space.id);
    expect(found?.name, 'Семья');
    expect(fake.docs.containsKey('invites/${space.inviteCode}'), isTrue);
  });

  test('eventsInWindow keeps in-range titles', () async {
    final fake = FakeFirebaseRest();
    final rest = cloud(fake);
    final space = await rest.createSpace(
      name: 'Семья',
      kind: ProfileKind.collaborative,
    );
    await rest.upsertEvent(
      SpaceEventRecord(
        id: 'e-in',
        spaceId: space.id,
        authorId: rest.currentUserId ?? '',
        start: DateTime.utc(2026, 11, 18, 10),
        end: DateTime.utc(2026, 11, 18, 11),
        title: 'школа',
        updatedAt: DateTime.utc(2026, 11, 18, 9),
      ),
    );
    await rest.upsertEvent(
      SpaceEventRecord(
        id: 'e-out',
        spaceId: space.id,
        authorId: rest.currentUserId ?? '',
        start: DateTime.utc(2025, 1, 1, 10),
        end: DateTime.utc(2025, 1, 1, 11),
        title: 'старое',
        updatedAt: DateTime.utc(2025, 1, 1),
      ),
    );
    final inWindow = await rest.eventsInWindow(
      spaceId: space.id,
      start: DateTime.utc(2026, 9, 1),
      end: DateTime.utc(2027, 1, 1),
    );
    expect(inWindow.map((e) => e.title), ['школа']);
  });

  test('slotLocks reject a second booking of the same slot', () async {
    final fake = FakeFirebaseRest();
    final rest = cloud(fake);
    final space = await rest.createSpace(
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    final start = DateTime.utc(2026, 11, 18, 10);
    final end = start.add(const Duration(hours: 1));
    final first = await rest.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Клиент'},
    );
    expect(first.fields['name'], 'Клиент');
    expect(memberDisplayName(first.fields), isNot('Guest'));
    expect(memberDisplayName(first.fields), isNot('Гость'));
    await expectLater(
      rest.bookSlot(
        spaceId: space.id,
        serviceId: 's1',
        start: start,
        end: end,
        fields: const {'name': 'Другой'},
      ),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', 'slot taken'),
      ),
    );
    final events = await rest.eventsInWindow(
      spaceId: space.id,
      start: DateTime.utc(2026, 11, 1),
      end: DateTime.utc(2026, 12, 1),
    );
    expect(events, hasLength(1));
    expect(events.single.title, 'Клиент');
  });

  test('cancelBooking commit frees the slot lock', () async {
    final fake = FakeFirebaseRest();
    final rest = cloud(fake);
    final space = await rest.createSpace(
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    final start = DateTime.utc(2026, 11, 18, 10);
    final end = start.add(const Duration(hours: 1));
    final first = await rest.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Клиент'},
    );
    await rest.cancelBooking(spaceId: space.id, requestId: first.id);
    final second = await rest.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Другой'},
    );
    expect(second.status, SpaceRequestStatus.confirmed);
    final events = await rest.eventsInWindow(
      spaceId: space.id,
      start: DateTime.utc(2026, 11, 1),
      end: DateTime.utc(2026, 12, 1),
    );
    expect(events, hasLength(1));
    expect(events.single.title, 'Другой');
  });

  test('rescheduleBooking commit frees the previous lock', () async {
    final fake = FakeFirebaseRest();
    final rest = cloud(fake);
    final space = await rest.createSpace(
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    final start = DateTime.utc(2026, 11, 18, 10);
    final moved = DateTime.utc(2026, 11, 18, 13);
    final end = start.add(const Duration(hours: 1));
    final first = await rest.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Клиент'},
    );
    await rest.rescheduleBooking(
      spaceId: space.id,
      requestId: first.id,
      start: moved,
      end: moved.add(const Duration(hours: 1)),
    );
    final again = await rest.bookSlot(
      spaceId: space.id,
      serviceId: 's1',
      start: start,
      end: end,
      fields: const {'name': 'Другой'},
    );
    expect(again.status, SpaceRequestStatus.confirmed);
  });

  test('quota maps RESOURCE_EXHAUSTED to SpaceQuotaExceeded', () async {
    final fake = FakeFirebaseRest()..failNextCommitWithQuota = true;
    final rest = cloud(fake);
    await expectLater(
      rest.createSpace(name: 'A', kind: ProfileKind.collaborative),
      throwsA(isA<SpaceQuotaExceeded>()),
    );
    expect(rest.quotaExceeded, isTrue);
  });

  test('join uses creator fields, never Guest', () async {
    final fake = FakeFirebaseRest();
    final owner = cloud(fake);
    final space = await owner.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
      ownerName: 'Мария',
    );
    final member = RestSpaceCloud(
      config: config,
      httpClient: fake.client,
      authStore: MemoryRestAuthStore(),
      googleIdToken: () async => 'other-google',
      newId: () => 'memberidxxxxxxxxxxxx',
    );
    await member.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Папа'},
    );
    final people = await owner.members(space.id);
    expect(people.map((m) => m.displayName), containsAll(['Мария', 'Папа']));
    expect(people.any((m) => m.displayName == 'Дом'), isFalse);
    expect(people.any((m) => m.displayName == 'Guest'), isFalse);

    await member.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Другой'},
    );
    final again = await owner.members(space.id);
    expect(again.where((m) => m.displayName == 'Папа'), hasLength(1));
    expect(again.any((m) => m.displayName == 'Другой'), isFalse);
  });

  test('group plan vote is stored on the invite token', () async {
    final fake = FakeFirebaseRest();
    final owner = cloud(fake);
    final space = await owner.createSpace(
      name: 'Дом',
      kind: ProfileKind.collaborative,
    );
    final plan = await owner.createGroupPlan(
      spaceId: space.id,
      title: 'Ужин',
      slots: const [],
    );
    final guest = RestSpaceCloud(
      config: config,
      httpClient: fake.client,
      authStore: MemoryRestAuthStore(),
      googleIdToken: () async => 'guest-google',
      newId: () => 'voteidxxxxxxxxxxxxxx',
    );
    final voted = await guest.castVote(
      token: plan.token,
      participantName: 'Оля',
      slotIds: const [],
    );
    expect(voted.votes.single.participantName, 'Оля');
    final again = await guest.getPlanByToken(plan.token);
    expect(again?.title, 'Ужин');
    expect(again?.votes.single.participantName, 'Оля');
    expect(
      fake.docs.keys.any(
        (path) => path.startsWith('planInvites/${plan.token}/votes/'),
      ),
      isTrue,
    );
    expect(
      fake.docs.keys.any((path) => path.contains('/plans/${plan.id}/votes/')),
      isFalse,
    );
  });

  test('codec round-trips timestamps and maps', () {
    final encoded = encodeFirestoreFields({
      'start': DateTime.utc(2026, 11, 18, 10),
      'payload': {'title': 'школа', 'reminderMinutesBefore': 15},
    });
    final decoded = decodeFirestoreFields(encoded);
    expect(decoded['start'], DateTime.utc(2026, 11, 18, 10));
    expect((decoded['payload'] as Map)['title'], 'школа');
  });

  test('desktop Google auth URL uses PKCE loopback', () {
    final url = googleAuthorizationUrl(
      clientId: 'desk.apps.googleusercontent.com',
      redirectUri: 'http://127.0.0.1:1234',
      state: 'st',
      codeChallenge: pkceChallenge('verifier-value-verifier-value-verifier-12'),
    );
    expect(url.host, 'accounts.google.com');
    expect(url.queryParameters['code_challenge_method'], 'S256');
    expect(url.queryParameters['redirect_uri'], 'http://127.0.0.1:1234');
    expect(url.queryParameters['client_id'], contains('desk.apps'));
  });

  test(
    'event lock create is exists-false and live foreign write is skipped',
    () async {
      final fake = FakeFirebaseRest();
      final rest = cloud(fake);
      final space = await rest.createSpace(
        name: 'Дом',
        kind: ProfileKind.collaborative,
      );
      final first = await rest.acquireEventLock(
        spaceId: space.id,
        eventId: 'school',
        deviceId: 'phone',
      );
      expect(first?.deviceId, 'phone');
      expect(
        fake.docs.containsKey('spaces/${space.id}/eventLocks/school'),
        isTrue,
      );
      final denied = await rest.acquireEventLock(
        spaceId: space.id,
        eventId: 'school',
        deviceId: 'tablet',
      );
      expect(denied, isNull);
      final stored = fake.docs['spaces/${space.id}/eventLocks/school']!;
      expect(stored['deviceId'], 'phone');
    },
  );

  test('watchSpace stops emitting after cancel', () async {
    final fake = FakeFirebaseRest();
    final rest = cloud(fake);
    var ticks = 0;
    final sub = rest.watchSpace('space').listen((_) => ticks++);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final before = ticks;
    expect(before, greaterThan(0));
    await sub.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(ticks, before);
  });
}
