import 'dart:async';

import '../../calendar/calendar_types.dart';
import '../../cloud/space_cloud.dart';
import '../../cloud/space_sync_pending.dart';
import '../../data/profiles/profile_kind.dart';
import 'event_lock.dart';

export 'event_lock.dart';

/// Result of taking or skipping an event edit lock.
class EventLockResult {
  const EventLockResult({
    required this.acquired,
    this.skipped = false,
    this.holder,
  });

  final bool acquired;
  final bool skipped;
  final RemoteEventLock? holder;
}

/// Лок события в общем календаре. Без облака — skip, как раньше.
final class EventLockService {
  EventLockService({
    this.cloud,
    this.deviceId,
    this.remoteReady,
    this.findEvent,
    this.profileKind,
    this.lockSpaceIds,
    this.onOtherLocksChanged,
    this.now,
    this.heartbeat = eventLockHeartbeat,
  });

  final SpaceCloud? cloud;
  final String Function()? deviceId;
  final bool Function()? remoteReady;
  final AppEvent? Function(String eventId)? findEvent;
  final ProfileKind Function(String profileId)? profileKind;
  final Iterable<String> Function()? lockSpaceIds;
  final void Function()? onOtherLocksChanged;
  final DateTime Function()? now;
  final Duration heartbeat;

  final _held = <String, String>{};
  List<RemoteEventLock> _cached = const [];
  Timer? _heartbeat;
  var _disposed = false;

  List<RemoteEventLock> get cachedActive => List.unmodifiable(_cached);

  String _device() => deviceId?.call() ?? '';

  DateTime _clock() => (now?.call() ?? DateTime.now()).toUtc();

  bool _ready() => remoteReady?.call() ?? false;

  Set<String> _otherIds() {
    final mine = _device();
    final clock = _clock();
    return {
      for (final lock in _cached)
        if (lock.isHeldByOther(mine, clock)) lock.eventId,
    };
  }

  void _publishIfOtherChanged(Set<String> before) {
    final after = _otherIds();
    if (before.length == after.length && before.containsAll(after)) return;
    onOtherLocksChanged?.call();
  }

  bool isLockedByOther(String eventId) {
    final mine = _device();
    final clock = _clock();
    for (final lock in _cached) {
      if (lock.eventId != eventId) continue;
      return lock.isHeldByOther(mine, clock);
    }
    return false;
  }

  Future<EventLockResult> acquire(String eventId) async {
    if (_disposed) {
      return const EventLockResult(acquired: true, skipped: true);
    }
    if (!_ready() || cloud == null || _device().isEmpty) {
      return const EventLockResult(acquired: true, skipped: true);
    }
    final event = findEvent?.call(eventId);
    if (event == null) {
      return const EventLockResult(acquired: true, skipped: true);
    }
    final spaceId = event.contextProfileId ?? '';
    if (spaceId.isEmpty) {
      return const EventLockResult(acquired: true, skipped: true);
    }
    final kind = profileKind?.call(spaceId) ?? ProfileKind.personal;
    if (!shouldLockSpaceEvent(profileKind: kind, event: event)) {
      return const EventLockResult(acquired: true, skipped: true);
    }
    try {
      final lock = await cloud!.acquireEventLock(
        spaceId: spaceId,
        eventId: eventId,
        deviceId: _device(),
      );
      if (lock == null) {
        await refreshActive();
        RemoteEventLock? holder;
        for (final item in _cached) {
          if (item.eventId == eventId) holder = item;
        }
        return EventLockResult(acquired: false, holder: holder);
      }
      _held[eventId] = spaceId;
      _upsertCache(lock);
      _ensureHeartbeat();
      return EventLockResult(acquired: true, holder: lock);
    } catch (_) {
      return const EventLockResult(acquired: true, skipped: true);
    }
  }

  Future<void> release([String? eventId]) async {
    if (_disposed) return;
    final ids = eventId == null ? _held.keys.toList() : [eventId];
    for (final id in ids) {
      final spaceId = _held.remove(id);
      if (spaceId == null || cloud == null) continue;
      try {
        await cloud!.releaseEventLock(
          spaceId: spaceId,
          eventId: id,
          deviceId: _device(),
        );
      } catch (_) {}
      _expireCache(id);
    }
    if (_held.isEmpty) {
      _heartbeat?.cancel();
      _heartbeat = null;
    }
  }

  Future<List<RemoteEventLock>> refreshActive() async {
    if (_disposed || !_ready() || cloud == null) {
      _cached = const [];
      return _cached;
    }
    final before = _otherIds();
    final ids = lockSpaceIds?.call() ?? const <String>[];
    final next = <RemoteEventLock>[];
    try {
      for (final spaceId in ids) {
        if (spaceId.isEmpty) continue;
        next.addAll(await cloud!.listEventLocks(spaceId));
      }
      _cached = next;
    } catch (_) {
      return _cached;
    }
    _publishIfOtherChanged(before);
    return _cached;
  }

  void dispose() {
    _disposed = true;
    _heartbeat?.cancel();
    _heartbeat = null;
    _held.clear();
  }

  void _upsertCache(RemoteEventLock lock) {
    final next = [for (final item in _cached) if (item.eventId != lock.eventId) item, lock];
    _cached = next;
  }

  void _expireCache(String eventId) {
    _cached = [
      for (final item in _cached)
        if (item.eventId == eventId)
          RemoteEventLock(
            eventId: item.eventId,
            deviceId: item.deviceId,
            uid: item.uid,
            expiresAt: eventLockReleasedAt(),
          )
        else
          item,
    ];
  }

  void _ensureHeartbeat() {
    _heartbeat ??= Timer.periodic(heartbeat, (_) {
      unawaited(_heartbeatTick());
    });
  }

  Future<void> _heartbeatTick() async {
    if (_disposed || _held.isEmpty || cloud == null) return;
    final before = _otherIds();
    for (final entry in _held.entries.toList()) {
      try {
        final lock = await cloud!.acquireEventLock(
          spaceId: entry.value,
          eventId: entry.key,
          deviceId: _device(),
        );
        if (lock == null) {
          _held.remove(entry.key);
        } else {
          _upsertCache(lock);
        }
      } catch (_) {}
    }
    if (_held.isEmpty) {
      _heartbeat?.cancel();
      _heartbeat = null;
    }
    _publishIfOtherChanged(before);
  }
}
