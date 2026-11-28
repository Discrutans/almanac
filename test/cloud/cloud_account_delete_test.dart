import 'package:almanac/cloud/memory_space_cloud.dart';
import 'package:almanac/data/profiles/profile_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('owner delete removes owned space, billing and uid', () async {
    final cloud = MemorySpaceCloud();
    await cloud.signInOwner();
    final space = await cloud.createSpace(
      name: 'Family',
      kind: ProfileKind.collaborative,
    );
    await cloud.setOwnerBilling(subscribed: true);

    await cloud.deleteCloudAccount(spaceIds: [space.id]);

    expect(cloud.currentUserId, isNull);
    expect(await cloud.spaceById(space.id), isNull);
    await cloud.signInOwner();
    expect(await cloud.ownerBillingSubscribed(), isFalse);
  });

  test('member delete leaves the space and drops only self', () async {
    final cloud = MemorySpaceCloud();
    await cloud.signInOwner();
    final space = await cloud.createSpace(
      name: 'Family',
      kind: ProfileKind.collaborative,
    );
    cloud.becomeNewUser();
    await cloud.joinSpace(
      inviteCode: space.inviteCode,
      fields: const {'name': 'Guest'},
    );
    final memberId = cloud.currentUserId!;

    await cloud.deleteCloudAccount(spaceIds: [space.id]);

    expect(cloud.currentUserId, isNull);
    final leftover = await cloud.spaceById(space.id);
    expect(leftover, isNotNull);
    final members = await cloud.members(space.id);
    expect(members.map((member) => member.id), isNot(contains(memberId)));
    expect(members, isNotEmpty);
  });

  test('signOut keeps spaces', () async {
    final cloud = MemorySpaceCloud();
    await cloud.signInOwner();
    final space = await cloud.createSpace(
      name: 'Family',
      kind: ProfileKind.collaborative,
    );
    await cloud.signOut();
    expect(cloud.currentUserId, isNull);
    expect(await cloud.spaceById(space.id), isNotNull);
  });
}
