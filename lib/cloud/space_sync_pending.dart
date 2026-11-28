import '../calendar/calendar_types.dart';
import '../data/profiles/profile_kind.dart';

class SpaceSyncPending {
  final dirty = <String, SpaceSyncDirtyEntry>{};
  final tombstones = <String, String>{};

  bool get isEmpty => dirty.isEmpty && tombstones.isEmpty;

  Map<String, dynamic> dirtyToJson() => {
    for (final entry in dirty.entries) entry.key: entry.value.toJson(),
  };

  Map<String, String> tombstonesToJson() => Map<String, String>.from(tombstones);

  void restore({
    Map<String, SpaceSyncDirtyEntry>? dirtyEntries,
    Map<String, String>? tombstoneEntries,
  }) {
    dirty
      ..clear()
      ..addAll(dirtyEntries ?? const {});
    tombstones
      ..clear()
      ..addAll(tombstoneEntries ?? const {});
  }
}

class SpaceSyncDirtyEntry {
  const SpaceSyncDirtyEntry({
    required this.spaceId,
    required this.pushedAt,
  });

  final String spaceId;
  final DateTime pushedAt;

  Map<String, dynamic> toJson() => {
    'spaceId': spaceId,
    'pushedAt': pushedAt.toUtc().toIso8601String(),
  };

  factory SpaceSyncDirtyEntry.fromJson(String eventId, Object? raw) {
    if (raw is Map) {
      final spaceId = '${raw['spaceId'] ?? ''}'.trim();
      final pushed = DateTime.tryParse('${raw['pushedAt'] ?? ''}');
      return SpaceSyncDirtyEntry(
        spaceId: spaceId.isEmpty ? eventId : spaceId,
        pushedAt: (pushed ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc(),
      );
    }
    return SpaceSyncDirtyEntry(
      spaceId: '$raw'.trim().isEmpty ? eventId : '$raw'.trim(),
      pushedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

bool shouldPushSpaceEvent({
  required ProfileKind profileKind,
  required AppEvent event,
}) {
  if (profileKind == ProfileKind.personal) return false;
  if (event.isSavingsGoal) return false;
  final source = event.entrySource;
  if (source.isEphemeralView) return false;
  switch (source) {
    case CalendarEntrySource.scheduleGenerated:
    case CalendarEntrySource.scheduleOverride:
    case CalendarEntrySource.bookingOffer:
    case CalendarEntrySource.bookingSlot:
    case CalendarEntrySource.bookingPending:
    case CalendarEntrySource.guestCalendar:
    case CalendarEntrySource.savingsGoalProjected:
      return false;
    case CalendarEntrySource.personal:
    case CalendarEntrySource.booking:
      return true;
  }
}

bool shouldLockSpaceEvent({
  required ProfileKind profileKind,
  required AppEvent event,
}) {
  return shouldPushSpaceEvent(profileKind: profileKind, event: event);
}
