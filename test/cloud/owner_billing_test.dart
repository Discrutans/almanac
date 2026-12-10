import 'package:almanac/cloud/memory_space_cloud.dart';
import 'package:almanac/cloud/play_billing_entitlement.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _DenyBillingCloud extends MemorySpaceCloud {
  var writes = 0;

  @override
  Future<void> setOwnerBilling({required bool subscribed}) async {
    writes++;
    throw StateError('rules deny ownerBilling');
  }
}

void main() {
  test('owner billing on the same uid does not unlock entitlement', () async {
    final cloud = MemorySpaceCloud();
    await cloud.signInOwner();
    await cloud.setOwnerBilling(subscribed: true);
    final controller = EntitlementController(
      fakeFromEnvironment: false,
      resolveCloud: () => cloud,
    );
    expect(controller.current.isOwnerSubscribed, isFalse);
    await controller.refreshFromCloud();
    expect(controller.current.isOwnerSubscribed, isFalse);
    expect(controller.current.storeAvailable, isFalse);
  });

  test('missing owner billing stays unpaid', () async {
    final cloud = MemorySpaceCloud();
    await cloud.signInOwner();
    final controller = EntitlementController(
      fakeFromEnvironment: false,
      resolveCloud: () => cloud,
    );
    await controller.refreshFromCloud();
    expect(controller.current.isOwnerSubscribed, isFalse);
  });

  test('memory snapshot keeps owner billing', () async {
    final cloud = MemorySpaceCloud();
    await cloud.signInOwner();
    await cloud.setOwnerBilling(subscribed: true);
    final again = MemorySpaceCloud();
    again.restoreFromJson(cloud.toJson());
    expect(await again.ownerBillingSubscribed(), isTrue);
  });

  test('debug off on Android writes billing false', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final cloud = MemorySpaceCloud();
    await cloud.signInOwner();
    await cloud.setOwnerBilling(subscribed: true);
    final writes = <bool>[];
    final controller = EntitlementController(
      fakeFromEnvironment: false,
      resolveCloud: () => cloud,
    );
    controller.onBillingPushed = () {
      writes.add(true);
    };
    await controller.setDebugUnlocked(true);
    expect(await cloud.ownerBillingSubscribed(), isTrue);
    await controller.setDebugUnlocked(false);
    expect(await cloud.ownerBillingSubscribed(), isFalse);
    expect(writes, isNotEmpty);
  });

  test('denied billing write still notifies local sync', () async {
    final cloud = _DenyBillingCloud();
    await cloud.signInOwner();
    final controller = EntitlementController(
      fakeFromEnvironment: false,
      resolveCloud: () => cloud,
    );
    var pushed = 0;
    controller.onBillingPushed = () => pushed++;
    await controller.setDebugUnlocked(true);
    expect(controller.current.isOwnerSubscribed, isTrue);
    expect(pushed, 1);
    expect(cloud.writes, 1);
  });

  test('debug off on Windows does not clear billing', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final cloud = MemorySpaceCloud();
    await cloud.signInOwner();
    await cloud.setOwnerBilling(subscribed: true);
    final controller = EntitlementController(
      fakeFromEnvironment: false,
      resolveCloud: () => cloud,
    );
    await controller.setDebugUnlocked(true);
    await controller.setDebugUnlocked(false);
    expect(await cloud.ownerBillingSubscribed(), isTrue);
  });
}
