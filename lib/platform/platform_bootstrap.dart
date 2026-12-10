import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/app_providers.dart';
import '../platform/push_notification_service.dart';
import '../platform/high_refresh_rate.dart';
import '../state/session_pending_providers.dart';
import '../cloud/cloud_features.dart';
import '../cloud/firebase_bootstrap.dart';
import '../cloud/space_push_policy.dart';
import '../cloud/space_sync_service.dart';
import '../cloud/space_types.dart';
import '../data/profiles/profile_kind.dart';
import '../profiles/owner_cloud_card.dart';
import '../core/ui/almanac_feedback.dart';
import '../state/calendar_events_notifier.dart';

/// Подключает SpaceCloud при старте: watch, push, pending no-op.
class PlatformBootstrap extends ConsumerStatefulWidget {
  const PlatformBootstrap({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PlatformBootstrap> createState() => _PlatformBootstrapState();
}

class _PlatformBootstrapState extends ConsumerState<PlatformBootstrap>
    with WidgetsBindingObserver {
  static const _pendingPollInterval = Duration(seconds: 10);

  Timer? _pendingPollTimer;
  final _spaceWatches = <StreamSubscription<void>>[];
  final _lockWatches = <StreamSubscription<void>>[];
  var _tokenRefreshWired = false;
  var _lifecycle = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    _pendingPollTimer?.cancel();
    for (final sub in _spaceWatches) {
      unawaited(sub.cancel());
    }
    _spaceWatches.clear();
    _cancelEventLockWatches();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    if (state == AppLifecycleState.resumed) {
      unawaited(HighRefreshRate.configure());
      unawaited(_refreshRemote());
      _listenSpaces();
      _listenEventLocks();
    } else {
      _cancelSpaceWatches();
      _cancelEventLockWatches();
    }
  }

  Future<void> _bootstrap() async {
    final entitlement = ref.read(entitlementControllerProvider);
    entitlement.onBillingPushed = () => unawaited(syncOwnedSpaceFlags(ref));
    await entitlement.load();
    await entitlement.refreshFromCloud();
    await syncOwnedSpaceFlags(ref);
    await PushNotificationService.instance.initialize();
    PushNotificationService.instance.listen((_) => _refreshRemote());
    ref.read(localDataStoreProvider).onSpacePendingChanged = () {
      unawaited(_flushSpacePending());
    };
    _startPendingPoll();
    await _refreshRemote();
    _listenSpaces();
    _listenEventLocks();
    await _registerSpacePush();
  }

  SpaceSyncService _spaceSync() {
    return SpaceSyncService(
      cloud: ref.read(spaceCloudProvider),
      events: ref.read(eventRepositoryProvider),
      store: ref.read(localDataStoreProvider),
    );
  }

  Future<void> _flushSpacePending() async {
    if (!isRemoteSpaceCloudReady()) return;
    final sync = _spaceSync();
    try {
      final touched = await sync.flushPending(
        profiles: ref.read(contextProfilesProvider).profiles,
        onQuota: () {
          ref.read(spaceQuotaNoticeProvider.notifier).state = true;
        },
        onRescheduleFailed: (profile) {
          return sync.pullSpace(
            profile,
            months: spaceSyncMonths(
              subscribed: ref
                  .read(almanacEntitlementProvider)
                  .isOwnerSubscribed,
            ),
          );
        },
      );
      for (final spaceId in touched) {
        ref.invalidate(spaceRequestsProvider(spaceId));
      }
    } catch (error) {
      if (mounted) AlmanacFeedback.showSpaceSyncError(context, error);
    }
  }

  void _startPendingPoll() {
    _pendingPollTimer?.cancel();
    _pendingPollTimer = Timer.periodic(_pendingPollInterval, (_) {
      refreshRemoteSessionPending(ref);
    });
  }

  bool get _cloudCalendarVisible => shouldWatchCloudCalendar(
    remoteReady: isRemoteSpaceCloudReady(),
    lifecycle: _lifecycle,
    activeKind: ref.read(contextProfilesProvider).active.kind,
  );

  Future<void> _refreshRemote() async {
    await ref.read(entitlementControllerProvider).refreshFromCloud();
    await _flushSpacePending();
    if (_cloudCalendarVisible) {
      await _pullSpaces();
    }
    refreshRemoteSessionPending(ref);
    await _refreshEventLocks();
  }

  Future<void> _refreshEventLocks() async {
    try {
      await ref.read(eventLockServiceProvider).refreshActive();
    } catch (_) {
      // Locks are best-effort; edit still checks acquire().
    }
  }

  bool get _eventLocksVisible => shouldWatchEventLocks(
    remoteReady: isRemoteSpaceCloudReady(),
    lifecycle: _lifecycle,
    profileKinds: [
      for (final profile in ref.read(contextProfilesProvider).profiles)
        profile.kind,
    ],
  );

  void _cancelEventLockWatches() {
    for (final sub in _lockWatches) {
      unawaited(sub.cancel());
    }
    _lockWatches.clear();
  }

  void _listenEventLocks() {
    _cancelEventLockWatches();
    if (!_eventLocksVisible) return;
    final cloud = ref.read(spaceCloudProvider);
    final service = ref.read(eventLockServiceProvider);
    for (final profile in ref.read(contextProfilesProvider).profiles) {
      if (profile.kind == ProfileKind.personal) continue;
      _lockWatches.add(
        cloud.watchEventLocks(profile.id).listen((_) {
          unawaited(service.refreshActive());
        }),
      );
    }
  }

  Future<void> _pullSpaces() async {
    if (!isRemoteSpaceCloudReady() || !_cloudCalendarVisible) return;
    final months = spaceSyncMonths(
      subscribed: ref.read(almanacEntitlementProvider).isOwnerSubscribed,
    );
    final sync = _spaceSync();
    final active = ref.read(contextProfilesProvider).active;
    try {
      await sync.flushPending(
        profiles: ref.read(contextProfilesProvider).profiles,
        onQuota: () {
          ref.read(spaceQuotaNoticeProvider.notifier).state = true;
        },
      );
      await sync.pullSpace(active, months: months);
    } catch (error) {
      if (mounted) AlmanacFeedback.showSpaceSyncError(context, error);
    }
    ref.read(calendarEventsProvider.notifier).reload();
    unawaited(_registerSpacePush());
  }

  void _cancelSpaceWatches() {
    for (final sub in _spaceWatches) {
      unawaited(sub.cancel());
    }
    _spaceWatches.clear();
  }

  void _listenSpaces() {
    _cancelSpaceWatches();
    if (!_cloudCalendarVisible) return;
    final cloud = ref.read(spaceCloudProvider);
    final months = spaceSyncMonths(
      subscribed: ref.read(almanacEntitlementProvider).isOwnerSubscribed,
    );
    final sync = _spaceSync();
    final profile = ref.read(contextProfilesProvider).active;
    _spaceWatches.add(
      cloud.watchSpace(profile.id).listen((_) async {
        try {
          await sync.flushPending(
            profiles: ref.read(contextProfilesProvider).profiles,
            onQuota: () {
              ref.read(spaceQuotaNoticeProvider.notifier).state = true;
            },
          );
          await sync.pullSpace(profile, months: months);
          ref.invalidate(spaceRecordProvider(profile.id));
          ref.invalidate(spaceMembersProvider(profile.id));
          ref.invalidate(spaceServicesProvider(profile.id));
          ref.invalidate(spaceWindowsProvider(profile.id));
          ref.invalidate(spaceRequestsProvider(profile.id));
          ref.read(calendarEventsProvider.notifier).reload();
        } catch (error) {
          if (mounted) AlmanacFeedback.showSpaceSyncError(context, error);
        }
      }),
    );
  }

  Future<List<String>> _pushSpaceIds() async {
    final localSubscribed = ref
        .read(almanacEntitlementProvider)
        .isOwnerSubscribed;
    final cloud = ref.read(spaceCloudProvider);
    final profiles = ref.read(contextProfilesProvider).profiles;
    final spacesById = <String, SpaceRecord>{};
    for (final profile in profiles) {
      if (profile.kind == ProfileKind.personal) continue;
      try {
        final space = await cloud.spaceById(profile.id);
        if (space != null) spacesById[profile.id] = space;
      } catch (_) {}
    }
    return spaceIdsForPushToken(
      localSubscribed: localSubscribed,
      profiles: profiles,
      spacesById: spacesById,
    );
  }

  Future<void> _registerSpacePush() async {
    if (!isRemoteSpaceCloudReady()) return;
    if (!_tokenRefreshWired) {
      _tokenRefreshWired = true;
      PushNotificationService.instance.listenTokenRefresh((value) {
        unawaited(_registerSpacePushToken(value));
      });
    }
    final spaceIds = await _pushSpaceIds();
    final localSubscribed = ref
        .read(almanacEntitlementProvider)
        .isOwnerSubscribed;
    if (!shouldRegisterSpacePush(
      localSubscribed: localSubscribed,
      spaceIds: spaceIds,
    )) {
      return;
    }
    final profileId = ref.read(activeProfileIdProvider);
    final appConfig = ref.read(appConfigProvider);
    final config = ref
        .read(platformConfigRepositoryProvider)
        .getOrCreateConfig(profileId: profileId);
    final token = await PushNotificationService.instance.currentToken(
      config: appConfig,
      platformConfig: config,
    );
    if (token != null && token.isNotEmpty) {
      await _registerSpacePushToken(token, spaceIds: spaceIds);
    }
  }

  Future<void> _registerSpacePushToken(
    String token, {
    Iterable<String>? spaceIds,
  }) async {
    final cloud = ref.read(spaceCloudProvider);
    if (!isRemoteSpaceCloudReady()) return;
    final ids = spaceIds?.toList() ?? await _pushSpaceIds();
    final localSubscribed = ref
        .read(almanacEntitlementProvider)
        .isOwnerSubscribed;
    if (!shouldRegisterSpacePush(
      localSubscribed: localSubscribed,
      spaceIds: ids,
    )) {
      return;
    }
    if (ids.isEmpty) return;
    try {
      await cloud.registerPushToken(token, spaceIds: ids);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(platformSettingsRevisionProvider, (previous, next) {
      if (previous != next) {
        unawaited(_registerSpacePush());
        unawaited(_refreshRemote());
        _listenSpaces();
        _listenEventLocks();
      }
    });
    ref.listen(activeProfileIdProvider, (previous, next) {
      if (previous != next) {
        _listenSpaces();
        _listenEventLocks();
        if (_cloudCalendarVisible) unawaited(_pullSpaces());
        unawaited(_registerSpacePush());
      }
    });
    ref.listen(almanacEntitlementProvider, (previous, next) {
      if (previous != next) unawaited(_registerSpacePush());
    });
    return widget.child;
  }
}
