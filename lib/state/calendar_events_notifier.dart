import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/localization/app_localizations.dart';
import '../booking/booking_offer.dart';
import '../booking/booking_types.dart';
import '../data/events/calendar_entry_expander.dart';
import '../calendar/calendar_event_index.dart';
import '../calendar/calendar_types.dart';
import '../notifications/event_reminder_service.dart';
import '../cloud/space_slot_projection.dart';
import '../state/space_providers.dart';
import '../data/profiles/profile_kind.dart';
import '../booking/pending_booking_calendar_projection.dart';
import '../calendar/guest_calendar_projection.dart';
import '../platform/today_home_widget_service.dart';
import 'app_providers.dart';
import 'calendar_filter_providers.dart';
import 'session_pending_providers.dart';
import 'calendar_navigation_notifier.dart';
import 'inbox_attention_revision.dart';

/// Состояние загрузки событий для текущего периода календаря.
class CalendarEventsState {
  const CalendarEventsState({required this.events, this.hasError = false});

  /// События, попадающие в [CalendarNavigationState.visibleRange].
  final List<AppEvent> events;

  /// Ошибка при чтении репозитория.
  final bool hasError;

  static const empty = CalendarEventsState(events: []);
}

/// Загружает события видимых профилей для активного диапазона навигации.
class CalendarEventsNotifier extends Notifier<CalendarEventsState> {
  String? _reminderSyncKey;

  @override
  CalendarEventsState build() {
    ref.watch(calendarNavigationProvider);
    final profileIds = ref.watch(visibleProfileIdsProvider);
    ref.watch(activeProfileIdProvider);
    final schedulesVersion = ref.watch(schedulesVersionProvider);
    final savingsGoalsVersion = ref.watch(savingsGoalsVersionProvider);
    ref.watch(pendingBookingsProvider);
    ref.watch(remoteSessionPendingListProvider);
    ref.watch(activeProfileAccessProvider);
    final locale = ref.watch(appLocaleProvider);
    final settingsRevision = ref.watch(platformSettingsRevisionProvider);
    final inboxRev = ref.watch(inboxAttentionRevisionProvider);
    for (final profile in ref.watch(contextProfilesProvider).profiles) {
      if (profile.kind == ProfileKind.personal) continue;
      ref.watch(spaceServicesProvider(profile.id));
      ref.watch(spaceWindowsProvider(profile.id));
      ref.watch(spaceRequestsProvider(profile.id));
      ref.watch(spaceMembersProvider(profile.id));
    }

    final syncKey =
        '${profileIds.join(',')}|$schedulesVersion|$savingsGoalsVersion|$locale|$settingsRevision|$inboxRev';
    final shouldSyncReminders = _reminderSyncKey != syncKey;
    if (shouldSyncReminders) {
      _reminderSyncKey = syncKey;
    }

    final result = _loadEvents();
    if (shouldSyncReminders) {
      _syncReminders();
    }
    return result;
  }

  /// Перечитывает события (после создания, редактирования, удаления).
  void reload() {
    state = _loadEvents();
    _syncReminders();
  }

  /// Мгновенно подставляет правки в UI до записи на диск.
  void applyLocalEventUpdates(List<AppEvent> updated) {
    if (updated.isEmpty) return;
    final byId = {for (final event in updated) event.id: event};
    state = CalendarEventsState(
      events: [for (final event in state.events) byId[event.id] ?? event],
      hasError: state.hasError,
    );
  }

  CalendarEventsState _loadEvents() {
    try {
      final range = ref.read(calendarNavigationProvider).visibleRange();
      final profileIds = ref.read(visibleProfileIdsProvider);
      final merged = CalendarEntryExpander.expandVisibleProfiles(
        eventRepository: ref.read(eventRepositoryProvider),
        savingsGoalRepository: ref.read(savingsGoalRepositoryProvider),
        profileIds: profileIds,
        rangeStart: range.start,
        rangeEnd: range.end,
      );

      final bookingRepo = ref.read(bookingRepositoryProvider);
      final localPending = <BookingRequest>[];
      for (final profileId in profileIds) {
        localPending.addAll(
          bookingRepo.getPendingRequests(profileId: profileId),
        );
      }

      merged.addAll(
        PendingBookingCalendarProjection.expandForProfiles(
          localPending: localPending,
          remotePending: ref.read(activeProfileAccessProvider).canBookOnly
              ? const []
              : ref.read(remoteSessionPendingListProvider),
          rangeStart: range.start,
          rangeEnd: range.end,
        ),
      );

      for (final profile in ref.read(contextProfilesProvider).profiles) {
        if (!profileIds.contains(profile.id)) continue;
        if (profile.kind == ProfileKind.personal) continue;
        final services = _readyList(
          ref.read(spaceServicesProvider(profile.id)),
        );
        final windows = _readyList(ref.read(spaceWindowsProvider(profile.id)));
        final requests = SpaceSlotProjection.occupancyOf(
          spaceId: profile.id,
          requests: _readyList(ref.read(spaceRequestsProvider(profile.id))),
          localEvents: merged,
        );
        merged.addAll(
          SpaceSlotProjection.expand(
            spaceId: profile.id,
            services: services,
            windows: windows,
            requests: requests,
            rangeStart: range.start,
            rangeEnd: range.end,
            asOwner: profile.access.isOwner,
          ),
        );
      }

      if (!ref.read(activeProfileAccessProvider).canBookOnly) {
        merged.addAll(
          GuestCalendarProjection.expandForProfiles(
            profileIds: profileIds,
            subscriptions: ref.read(localDataStoreProvider).allGuestCalendars(),
            rangeStart: range.start,
            rangeEnd: range.end,
          ),
        );
      }

      merged.sort((a, b) => a.start.compareTo(b.start));

      final access = ref.read(activeProfileAccessProvider);
      if (access.canBookOnly) {
        final l10n = AppLocalizations.forLocale(ref.read(appLocaleProvider));
        final active = ref.read(contextProfilesProvider).active;
        final visible = BookingOfferEvents.surfaceForGuest(
          events: merged,
          guestProfileId: active.id,
          occupiedTitle: l10n.bookingOccupied,
          guestName: active.name,
        );
        merged
          ..clear()
          ..addAll(visible);
      }

      final snapshot = List<AppEvent>.unmodifiable(merged);
      unawaited(
        Future.microtask(
          () => TodayHomeWidgetService.updateTodayEvents(snapshot),
        ),
      );

      return CalendarEventsState(events: merged);
    } catch (error, stackTrace) {
      debugPrint('CalendarEventsNotifier: $error\n$stackTrace');
      return const CalendarEventsState(events: [], hasError: true);
    }
  }

  List<T> _readyList<T>(AsyncValue<List<T>> value) =>
      value.unwrapPrevious().valueOrNull ?? const [];

  /// Проверено 2026-11-03: не менять без явного запроса.
  void _syncReminders() {
    Future.microtask(() {
      try {
        final configs = ref.read(platformConfigRepositoryProvider);
        final allIds = ref
            .read(contextProfileRepositoryProvider)
            .getAll()
            .map((profile) => profile.id)
            .toList();
        final enabledIds = allIds.where(
          (id) => configs.getOrCreateConfig(profileId: id).notificationsEnabled,
        );
        EventReminderService.instance.syncUpcomingFromRepository(
          eventRepository: ref.read(eventRepositoryProvider),
          profileIds: enabledIds,
          locale: ref.read(appLocaleProvider),
          localBellMinutes: ref
              .read(localDataStoreProvider)
              .inboxLocalBellMinutes,
        );
      } catch (_) {
        // Provider may be disposed after profile switch.
      }
    });
  }
}

final calendarEventsProvider =
    NotifierProvider<CalendarEventsNotifier, CalendarEventsState>(
      CalendarEventsNotifier.new,
    );

/// События календаря с учётом цветового фильтра.
final filteredCalendarEventsProvider = Provider<List<AppEvent>>((ref) {
  final events = ref.watch(calendarEventsProvider).events;
  final colorFilter = ref.watch(eventColorFilterProvider);
  return filterEventsByColor(events, colorFilter);
});

/// Есть ли хотя бы одно видимое событие (без сборки нового списка).
final hasVisibleCalendarEventsProvider = Provider<bool>((ref) {
  final filter = ref.watch(eventColorFilterProvider);
  return ref.watch(
    calendarEventsProvider.select((state) {
      if (state.events.isEmpty) return false;
      if (filter.isEmpty) return true;
      for (final event in state.events) {
        if (eventMatchesColorFilter(event, filter)) return true;
      }
      return false;
    }),
  );
});

/// Индекс по дням — один обход списка на загрузку, общий для панелей.
final calendarEventsByDayProvider = Provider<Map<DateTime, List<AppEvent>>>((
  ref,
) {
  return indexEventsByDay(ref.watch(calendarEventsProvider).events);
});

/// Заметки и чек-листы без даты для Inbox.
final undatedInboxEventsProvider = Provider<List<AppEvent>>((ref) {
  ref.watch(calendarEventsProvider);
  final profileIds = ref.watch(visibleProfileIdsProvider);
  final repo = ref.watch(eventRepositoryProvider);
  final merged = <AppEvent>[];
  for (final profileId in profileIds) {
    merged.addAll(
      repo
          .getUndatedEvents(profileId: profileId)
          .map((event) => event.copyWith(contextProfileId: profileId)),
    );
  }
  return merged;
});
