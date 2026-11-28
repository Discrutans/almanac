import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/calendar_types.dart';
import '../calendar/event_profile_visual.dart';
import '../calendar/services/calendar_event_service.dart';
import '../calendar/widgets/chrome/event_preview_sheet.dart';
import '../calendar/widgets/event_list_item.dart';
import '../calendar/widgets/forms/create_event_dialog.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_feedback.dart';
import '../core/ui/almanac_scroll.dart';
import '../core/ui/almanac_sheets.dart';
import '../cloud/space_author.dart';
import '../cloud/space_types.dart';
import '../data/profiles/profile_kind.dart';
import '../data/events/recurrence_engine.dart';
import '../data/profiles/profile_scoped_repositories.dart';
import '../state/app_providers.dart';
import '../state/calendar_events_notifier.dart';
import '../state/calendar_filter_providers.dart';
import '../state/space_providers.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
class InboxUndatedPanel extends ConsumerWidget {
  const InboxUndatedPanel({
    super.key,
    this.onCreateUndated,
    this.onOpenEvent,
    this.showSectionTitle = true,
  });

  final VoidCallback? onCreateUndated;
  final ValueChanged<AppEvent>? onOpenEvent;
  final bool showSectionTitle;

  CalendarEventService _service(WidgetRef ref) {
    return CalendarEventService(
      eventRepository: ref.read(eventRepositoryProvider),
      combinedRepository: ref.read(combinedEventRepositoryProvider),
      activeProfileId: ref.read(activeProfileIdProvider),
    );
  }

  ProfileAccess _accessFor(WidgetRef ref, AppEvent event) {
    final state = ref.read(contextProfilesProvider);
    final profileId = event.contextProfileId;
    if (profileId != null) {
      for (final profile in state.profiles) {
        if (profile.id == profileId) return profile.access;
      }
    }
    return state.active.access;
  }

  Future<bool> _blockedByLock(
    BuildContext context,
    WidgetRef ref,
    AppEvent event,
  ) async {
    if (!_accessFor(ref, event).needsEventLocks) return false;
    final locks = ref.read(eventLockServiceProvider);
    await locks.refreshActive();
    if (!locks.isLockedByOther(event.id)) return false;
    if (context.mounted) {
      AlmanacFeedback.showError(
        context,
        AppLocalizations.of(context).eventLockedByOther,
      );
    }
    return true;
  }

  String? _profileLabel(
    AppEvent event,
    String activeProfileId,
    WidgetRef ref,
  ) {
    if (!isForeignProfileEvent(event, activeProfileId)) return null;
    final id = event.contextProfileId;
    if (id == null) return null;
    for (final profile in ref.read(contextProfilesProvider).profiles) {
      if (profile.id == id) return profile.name;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final raw = ref.watch(undatedInboxEventsProvider);
    final filter = ref.watch(inboxColorFilterProvider);
    final events = filterEventsByColor(raw, filter);
    final access = ref.watch(activeProfileAccessProvider);
    final activeProfileId = ref.watch(activeProfileIdProvider);

    return ListView(
      physics: AlmanacScroll.sheetPhysics(context),
      cacheExtent: AlmanacScroll.listCacheExtent,
      padding: EdgeInsets.zero,
      children: [
        if (showSectionTitle) ...[
          Text(
            l10n.undatedInboxSectionTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AlmanacSpacing.xs),
        ],
        if (access.canCreateEvents)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _createUndated(context, ref),
              icon: const Icon(Icons.sticky_note_2_outlined),
              label: Text(l10n.addUndatedNote),
            ),
          ),
        if (events.isEmpty)
          Text(
            l10n.undatedInboxEmpty,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.almanacColors.muted,
            ),
          )
        else
          for (final event in events)
            Padding(
              padding: const EdgeInsets.only(bottom: AlmanacSpacing.xs),
              child: EventListItem(
                event: event,
                activeProfileId: activeProfileId,
                profileLabel: _profileLabel(event, activeProfileId, ref),
                compactActions: true,
                dense: true,
                enableSwipe: _accessFor(ref, event).canEditEvents,
                onViewEvent: (item) => _open(context, ref, item),
                onEditEvent: (item) => _open(context, ref, item),
                onDeleteEvent: _accessFor(ref, event).canDeleteEvents
                    ? (item) async {
                        if (await _blockedByLock(context, ref, item)) {
                          return false;
                        }
                        _service(ref).deletePersonalEvent(item);
                        ref.read(calendarEventsProvider.notifier).reload();
                        return true;
                      }
                    : (_) async => false,
                onEventUpdated: _accessFor(ref, event).canEditEvents
                    ? (item) {
                        unawaited(() async {
                          if (await _blockedByLock(context, ref, item)) return;
                          _service(ref).updatePersonalEvent(
                            source: event,
                            updated: item,
                          );
                          ref.read(calendarEventsProvider.notifier).reload();
                        }());
                      }
                    : null,
                onMoveToDate: _accessFor(ref, event).canEditEvents
                    ? (item, date) {
                        unawaited(() async {
                          if (await _blockedByLock(context, ref, item)) return;
                          _service(ref).movePersonalEventToDateTime(
                            event: item,
                            targetDate: date,
                          );
                          ref.read(calendarEventsProvider.notifier).reload();
                        }());
                      }
                    : null,
              ),
            ),
      ],
    );
  }

  Future<void> _createUndated(BuildContext context, WidgetRef ref) async {
    final createUndated = onCreateUndated;
    if (createUndated != null) {
      createUndated();
      return;
    }
    await CreateEventDialog.show(
      context: context,
      date: DateTime.now(),
      existingEvents: const [],
      initialKind: CalendarEntryKind.note,
      initialUndated: true,
      size: AlmanacPanelSize.cover,
      onPersist: (event) async {
        final String profileId =
            event.contextProfileId ?? ref.read(activeProfileIdProvider);
        final cloud = ref.read(spaceCloudProvider);
        final cloudUid = cloud.currentUserId;
        var members =
            ref.read(spaceMembersProvider(profileId)).valueOrNull ??
            const <SpaceMember>[];
        if (members.isEmpty && cloudUid != null && cloudUid.isNotEmpty) {
          try {
            members = await cloud.members(profileId);
          } catch (_) {}
        }
        var toSave = stampSpaceAuthor(
          event: event.copyWith(isUndated: true),
          uid: cloudUid,
          members: members,
        );
        _service(ref).createPersonalEvent(
          toSave,
          ProfileScopedEventRepository(
            ref.read(eventRepositoryProvider),
            profileId,
          ),
        );
        ref.read(calendarEventsProvider.notifier).reload();
      },
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, AppEvent event) {
    final openEvent = onOpenEvent;
    if (openEvent != null) {
      openEvent(event);
      return Future.value();
    }
    final access = _accessFor(ref, event);
    final locks = ref.read(eventLockServiceProvider);
    return EventPreviewSheet.show(
      context: context,
      event: event,
      activeProfileId: ref.read(activeProfileIdProvider),
      size: AlmanacPanelSize.cover,
      compactWidth: false,
      allowEdit: access.canEditEvents,
      acquireEditLock: access.needsEventLocks && access.canEditEvents
          ? () async {
              final result = await locks.acquire(event.id);
              return result.acquired;
            }
          : null,
      releaseEditLock: access.needsEventLocks && access.canEditEvents
          ? () => locks.release(event.id)
          : null,
      onEventUpdated: access.canEditEvents
          ? (updated) {
              _service(ref).updatePersonalEvent(
                source: event,
                updated: updated,
              );
              ref.read(calendarEventsProvider.notifier).reload();
            }
          : null,
      onSave: access.canEditEvents
          ? (
              updated, {
              recurrenceScope = RecurrenceEditScope.wholeSeries,
            }) async {
              _service(ref).persistEditedEvent(
                original: event,
                updated: updated,
                recurrenceScope: recurrenceScope,
              );
              ref.read(calendarEventsProvider.notifier).reload();
            }
          : null,
      onDelete: access.canDeleteEvents
          ? (target) async {
              if (await _blockedByLock(context, ref, target)) return;
              _service(ref).deletePersonalEvent(target);
              ref.read(calendarEventsProvider.notifier).reload();
            }
          : null,
    );
  }
}
