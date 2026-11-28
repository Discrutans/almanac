import 'package:almanac/cloud/cloud_features.dart';
import 'package:almanac/cloud/space_push_policy.dart';
import 'package:almanac/cloud/space_types.dart';
import 'package:almanac/data/profiles/context_profile.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:flutter_test/flutter_test.dart';

SpaceRecord _space({
  required String id,
  required ProfileKind kind,
  required bool rosterOpen,
}) {
  return SpaceRecord(
    id: id,
    ownerId: 'owner',
    name: id,
    kind: kind,
    inviteCode: 'code$id',
    rosterOpen: rosterOpen,
  );
}

void main() {
  test('unpaid member of a paid space can register a token', () {
    expect(
      shouldRegisterSpacePush(localSubscribed: false, spaceIds: ['home']),
      isTrue,
    );
    expect(
      shouldRegisterSpacePush(localSubscribed: false, spaceIds: const []),
      isFalse,
    );
    expect(
      shouldRegisterSpacePush(localSubscribed: true, spaceIds: const []),
      isTrue,
    );
  });

  test('token goes to rosterOpen spaces or owned spaces of a paid owner', () {
    const home = ContextProfile(
      id: 'home',
      name: 'Семья',
      kind: ProfileKind.collaborative,
      role: ProfileRole.member,
    );
    const studio = ContextProfile(
      id: 'studio',
      name: 'Студия',
      kind: ProfileKind.booking,
    );
    const personal = ContextProfile(id: 'me', name: 'Я');
    final spaces = {
      'home': _space(
        id: 'home',
        kind: ProfileKind.collaborative,
        rosterOpen: true,
      ),
      'studio': _space(
        id: 'studio',
        kind: ProfileKind.booking,
        rosterOpen: false,
      ),
    };

    expect(
      spaceIdsForPushToken(
        localSubscribed: false,
        profiles: const [personal, home, studio],
        spacesById: spaces,
      ),
      ['home'],
    );
    expect(
      spaceIdsForPushToken(
        localSubscribed: true,
        profiles: const [personal, home, studio],
        spacesById: spaces,
      ),
      ['home', 'studio'],
    );
  });

  test('event push is create-only and skips undated and author', () {
    expect(
      shouldSendSpaceEventPush(
        isCreate: false,
        isUndated: false,
        authorId: 'a',
        recipientId: 'b',
      ),
      isFalse,
    );
    expect(
      shouldSendSpaceEventPush(
        isCreate: true,
        isUndated: true,
        authorId: 'a',
        recipientId: 'b',
      ),
      isFalse,
    );
    expect(
      shouldSendSpaceEventPush(
        isCreate: true,
        isUndated: false,
        authorId: 'a',
        recipientId: 'a',
      ),
      isFalse,
    );
    expect(
      shouldSendSpaceEventPush(
        isCreate: true,
        isUndated: false,
        authorId: 'a',
        recipientId: 'b',
      ),
      isTrue,
    );
  });

  test('usePush and extraSpace stay Play-gated', () {
    expect(canUseCloudFeature(CloudFeature.usePush), isFalse);
    expect(
      canUseCloudFeature(CloudFeature.usePush, subscribed: true),
      isTrue,
    );
    expect(canUseCloudFeature(CloudFeature.extraSpace), isFalse);
    expect(
      canUseCloudFeature(CloudFeature.extraSpace, subscribed: true),
      isTrue,
    );
  });
}
