import 'package:flutter/material.dart';

import '../calendar/calendar_types.dart';
import '../data/events/event_repository.dart';
import '../data/local/local_data_store.dart';
import '../data/profiles/context_profile.dart';
import 'cloud_features.dart';
import 'space_cloud.dart';
import 'space_author.dart';
import 'space_event_codec.dart';
import '../platform/session_types.dart';
import 'space_quota.dart';
import 'space_sync_pending.dart';
import 'space_sync_window.dart';
import 'space_types.dart';

class SpaceSyncService {
  SpaceSyncService({
    required this.cloud,
    required this.events,
    this.store,
    SpaceSyncPending? pending,
  }) : pending = pending ?? store?.spaceSyncPending ?? SpaceSyncPending();

  final SpaceCloud cloud;
  final EventRepository events;
  final LocalDataStore? store;
  final SpaceSyncPending pending;

  Future<void> pullSpace(
    ContextProfile profile, {
    DateTime? now,
    int months = 2,
  }) async {
    if (profile.kind == ProfileKind.personal) return;
    if (!cloud.isConfigured) return;
    final window = spaceSyncWindow(now ?? DateTime.now(), months: months);
    final remote = await cloud.eventsInWindow(
      spaceId: profile.id,
      start: window.start,
      end: window.end,
    );
    events.ensureProfile(profile.id);
    final applying = events is InMemoryEventRepository
        ? events as InMemoryEventRepository
        : null;
    applying?.suppressCloudSync = true;
    try {
      _mergeRemote(profile: profile, remote: remote, window: window);
    } finally {
      applying?.suppressCloudSync = false;
    }
    try {
      await repairOwnerPublishedBooking(
        space: await cloud.spaceById(profile.id),
        uid: cloud.currentUserId,
        services: () => cloud.services(profile.id),
        open: () => cloud.setSpaceFlags(profile.id, bookingOpen: true),
      );
    } catch (_) {}
  }

  void _mergeRemote({
    required ContextProfile profile,
    required List<SpaceEventRecord> remote,
    required DateTimeRange window,
  }) {
    final remoteById = {for (final record in remote) record.id: record};
    final localMasters = [...events.getMasterEvents(profileId: profile.id)];
    final localById = {for (final event in localMasters) event.id: event};

    for (final record in remote) {
      if (pending.tombstones.containsKey(record.id)) continue;
      final dirty = pending.dirty[record.id];
      if (dirty != null && record.updatedAt.isBefore(dirty.pushedAt)) {
        continue;
      }
      final app = appEventFromSpace(record);
      final current = localById[app.id];
      if (current == null) {
        events.addEvent(profileId: profile.id, event: app);
      } else {
        events.updateEvent(
          profileId: profile.id,
          event: current,
          updatedEvent: mergePulledSpaceEvent(
            remote: app,
            local: current,
            payload: record.payload,
          ),
        );
      }
      if (dirty != null && !record.updatedAt.isBefore(dirty.pushedAt)) {
        pending.dirty.remove(record.id);
        store?.clearSpaceEventDirty(record.id);
      }
    }

    for (final event in localMasters) {
      if (pending.dirty.containsKey(event.id)) continue;
      if (!eventOverlapsSyncWindow(
        start: event.start,
        end: event.end,
        window: window,
      )) {
        continue;
      }
      if (remoteById.containsKey(event.id)) continue;
      if (pending.tombstones.containsKey(event.id)) continue;
      if (!shouldPushSpaceEvent(profileKind: profile.kind, event: event)) {
        continue;
      }
      events.deleteEvent(profileId: profile.id, eventId: event.id);
    }

    for (final eventId in [...pending.tombstones.keys]) {
      final spaceId = pending.tombstones[eventId];
      if (spaceId != profile.id) continue;
      if (remoteById.containsKey(eventId)) continue;
      pending.tombstones.remove(eventId);
      store?.clearSpaceEventTombstone(eventId);
    }
  }

  Future<void> pushEvent({
    required ContextProfile profile,
    required AppEvent event,
    required void Function() onQuota,
    DateTime? pushedAt,
  }) async {
    if (profile.kind == ProfileKind.personal) return;
    if (!cloud.isConfigured) return;
    if (!shouldPushSpaceEvent(profileKind: profile.kind, event: event)) {
      return;
    }
    final at = (pushedAt ?? DateTime.now()).toUtc();
    final author = event.authorId?.trim();
    final authorId = (author != null && author.isNotEmpty) ? author : '';
    pending.tombstones.remove(event.id);
    pending.dirty[event.id] = SpaceSyncDirtyEntry(
      spaceId: profile.id,
      pushedAt: at,
    );
    store?.markSpaceEventDirty(
      eventId: event.id,
      spaceId: profile.id,
      pushedAt: at,
    );
    try {
      await cloud.upsertEvent(
        spaceEventFromApp(
          event: event,
          spaceId: profile.id,
          authorId: authorId,
          updatedAt: at,
        ),
      );
    } catch (error) {
      if (isSpaceQuotaError(error)) {
        onQuota();
        return;
      }
      rethrow;
    }
  }

  Future<void> deleteRemote({
    required String spaceId,
    required String eventId,
    required void Function() onQuota,
  }) async {
    if (!cloud.isConfigured) return;
    pending.dirty.remove(eventId);
    pending.tombstones[eventId] = spaceId;
    store?.markSpaceEventDeleted(eventId: eventId, spaceId: spaceId);
    try {
      final requestId = AppEvent.bookingRequestId(eventId);
      if (requestId != null) {
        await cloud.cancelBooking(spaceId: spaceId, requestId: requestId);
      } else {
        await cloud.deleteEvent(spaceId: spaceId, eventId: eventId);
      }
    } catch (error) {
      if (isSpaceQuotaError(error)) {
        onQuota();
        return;
      }
      rethrow;
    }
  }

  /// Отправляет pending, затем можно pull. Не зависит от активного профиля.
  Future<Set<String>> flushPending({
    required Iterable<ContextProfile> profiles,
    required void Function() onQuota,
    Future<void> Function(ContextProfile profile)? onRescheduleFailed,
  }) async {
    if (!cloud.isConfigured) return const {};
    final byId = {for (final profile in profiles) profile.id: profile};
    final touched = <String>{};
    Object? failure;

    for (final entry in [...pending.tombstones.entries]) {
      final eventId = entry.key;
      final spaceId = entry.value;
      try {
        final requestId = AppEvent.bookingRequestId(eventId);
        if (requestId != null) {
          await cloud.cancelBooking(spaceId: spaceId, requestId: requestId);
        } else {
          await cloud.deleteEvent(spaceId: spaceId, eventId: eventId);
        }
        touched.add(spaceId);
      } catch (error) {
        if (isSpaceQuotaError(error)) {
          onQuota();
          continue;
        }
        failure ??= error;
      }
    }

    for (final entry in [...pending.dirty.entries]) {
      final eventId = entry.key;
      final dirty = entry.value;
      final profile = byId[dirty.spaceId];
      if (profile == null || profile.kind == ProfileKind.personal) continue;
      AppEvent? event;
      for (final item in events.getMasterEvents(profileId: dirty.spaceId)) {
        if (item.id == eventId) {
          event = item;
          break;
        }
      }
      if (event == null) continue;
      if (!shouldPushSpaceEvent(profileKind: profile.kind, event: event)) {
        pending.dirty.remove(eventId);
        store?.clearSpaceEventDirty(eventId);
        continue;
      }
      try {
        if (event.entrySource == CalendarEntrySource.booking) {
          final requestId = AppEvent.bookingRequestId(event.id);
          if (requestId != null) {
            final requests = await cloud.requests(dirty.spaceId);
            SpaceBookingRequest? current;
            for (final item in requests) {
              if (item.id == requestId) current = item;
            }
            if (current != null &&
                (current.start != event.start || current.end != event.end)) {
              await cloud.rescheduleBooking(
                spaceId: dirty.spaceId,
                requestId: requestId,
                start: event.start,
                end: event.end,
              );
            }
          }
        }
        await pushEvent(
          profile: profile,
          event: event,
          onQuota: onQuota,
          pushedAt: dirty.pushedAt,
        );
        touched.add(dirty.spaceId);
      } catch (error) {
        if (isSpaceQuotaError(error)) {
          onQuota();
          continue;
        }
        // Очередь не сбрасываем: правка остаётся локальной и уйдёт повторно.
        failure ??= error;
        final failed = byId[dirty.spaceId];
        if (failed != null && onRescheduleFailed != null) {
          try {
            await onRescheduleFailed(failed);
          } catch (pullError) {
            debugPrint('space resync after failed push: $pullError');
          }
        }
      }
    }
    if (failure != null) throw failure;
    return touched;
  }

  /// Запись клиента становится событием мастера в SQLite (напоминания).
  void persistBooking({
    required String spaceId,
    required SpaceBookingRequest request,
    List<SessionFormField> formFields = const [],
  }) {
    events.ensureProfile(spaceId);
    final id = AppEvent.bookingEventId(request.id);
    final title = memberDisplayName(request.fields);
    String hhmm(DateTime value) {
      final local = value.toLocal();
      return '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
    }

    final app = AppEvent(
      id: id,
      dateTimeRange: DateTimeRange(start: request.start, end: request.end),
      title: title,
      startTime: hhmm(request.start),
      endTime: hhmm(request.end),
      color: const Color(0xFF5A6B73),
      notes: bookingRequestNotes(request.fields, schema: formFields),
      reminderMinutesBefore: 15,
      contextProfileId: spaceId,
      explicitEntrySource: CalendarEntrySource.booking,
      authorId: request.memberId,
      authorDisplayName: title,
    );
    final applying = events is InMemoryEventRepository
        ? events as InMemoryEventRepository
        : null;
    applying?.suppressCloudSync = true;
    try {
      final existing = events
          .getMasterEvents(profileId: spaceId)
          .where((event) => event.id == id);
      if (existing.isEmpty) {
        events.addEvent(profileId: spaceId, event: app);
      } else {
        events.updateEvent(
          profileId: spaceId,
          event: existing.first,
          updatedEvent: app,
        );
      }
    } finally {
      applying?.suppressCloudSync = false;
    }
  }
}
