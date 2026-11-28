import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/almanac_entitlement.dart';
import '../cloud/firebase_bootstrap.dart';
import '../cloud/firebase_space_cloud.dart';
import '../cloud/play_billing_entitlement.dart';
import '../cloud/rest_space_cloud.dart';
import '../cloud/space_cloud.dart';
import '../cloud/space_cloud_select.dart';
import '../cloud/space_types.dart';
import '../data/profiles/profile_kind.dart';
import '../data/remote/event_lock_service.dart';
import 'core_providers.dart';
import 'profile_providers.dart';

final entitlementControllerProvider =
    ChangeNotifierProvider<EntitlementController>((ref) {
      return EntitlementController(
        resolveCloud: () => ref.read(spaceCloudProvider),
      );
    });

final almanacEntitlementProvider = Provider<AlmanacEntitlement>((ref) {
  return ref.watch(entitlementControllerProvider).current;
});

final firebaseCloudRevisionProvider = StateProvider<int>((ref) => 0);

void bumpFirebaseCloud(WidgetRef ref) {
  ref.read(firebaseCloudRevisionProvider.notifier).state++;
}

final spaceCloudProvider = Provider<SpaceCloud>((ref) {
  ref.watch(firebaseCloudRevisionProvider);
  switch (selectSpaceCloudTransport(
    nativeReady: isFirebaseAppReady(),
    restConfigured: isFirebaseRestConfigured(),
  )) {
    case SpaceCloudTransport.native:
      return FirebaseSpaceCloud();
    case SpaceCloudTransport.rest:
      return RestSpaceCloud.shared(currentFirebaseProjectConfig()!);
    case SpaceCloudTransport.memory:
      return ref.watch(localDataStoreProvider).localSpaceCloud;
  }
});

final eventLockServiceProvider = Provider<EventLockService>((ref) {
  final cloud = ref.watch(spaceCloudProvider);
  final store = ref.watch(localDataStoreProvider);
  final service = EventLockService(
    cloud: cloud,
    deviceId: () {
      final activeId = ref.read(contextProfilesProvider).active.id;
      return store.platformConfigRepository
          .getOrCreateConfig(profileId: activeId)
          .deviceId;
    },
    remoteReady: isRemoteSpaceCloudReady,
    findEvent: (id) {
      for (final profile in store.profileRepository.getAll()) {
        for (final event in store.eventRepository.getMasterEvents(
          profileId: profile.id,
        )) {
          if (event.id != id) continue;
          if (event.contextProfileId != null) return event;
          return event.copyWith(contextProfileId: profile.id);
        }
      }
      return null;
    },
    profileKind: (profileId) {
      for (final profile in store.profileRepository.getAll()) {
        if (profile.id == profileId) return profile.kind;
      }
      return ProfileKind.personal;
    },
    lockSpaceIds: () => [
      for (final profile in store.profileRepository.getAll())
        if (profile.kind != ProfileKind.personal) profile.id,
    ],
    onOtherLocksChanged: () {
      ref.read(eventLocksRevisionProvider.notifier).state++;
    },
  );
  ref.onDispose(service.dispose);
  return service;
});

final spaceQuotaNoticeProvider = StateProvider<bool>((ref) => false);

final spaceRecordProvider = FutureProvider.family<SpaceRecord?, String>((
  ref,
  spaceId,
) {
  return ref.watch(spaceCloudProvider).spaceById(spaceId);
});

final spaceMembersProvider = FutureProvider.family<List<SpaceMember>, String>((
  ref,
  spaceId,
) {
  return ref.watch(spaceCloudProvider).members(spaceId);
});

final spaceServicesProvider = FutureProvider.family<List<SpaceService>, String>(
  (ref, spaceId) {
    return ref.watch(spaceCloudProvider).services(spaceId);
  },
);

final spaceWindowsProvider =
    FutureProvider.family<List<SpaceWorkWindow>, String>((ref, spaceId) {
      return ref.watch(spaceCloudProvider).workWindows(spaceId);
    });

final spaceRequestsProvider =
    FutureProvider.family<List<SpaceBookingRequest>, String>((ref, spaceId) {
      return ref.watch(spaceCloudProvider).requests(spaceId);
    });

final activeProfileAccessProvider = Provider<ProfileAccess>((ref) {
  final override = ref.watch(profileAccessOverrideProvider);
  if (override != null) return override;
  final profile = ref.watch(contextProfilesProvider).active;
  final viewOnly =
      profile.kind == ProfileKind.collaborative &&
      ref.watch(spaceRecordProvider(profile.id)).valueOrNull?.membersViewOnly ==
          true;
  return ProfileAccess(profile.kind, profile.role, membersViewOnly: viewOnly);
});
