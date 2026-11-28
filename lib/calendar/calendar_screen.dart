import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/attachments/attachment_storage.dart';
import '../data/profiles/context_profile.dart';
import '../data/profiles/profile_scoped_repositories.dart';
import '../core/localization/app_localizations.dart';
import '../state/app_providers.dart';
import '../state/calendar_events_notifier.dart';
import '../state/calendar_filter_providers.dart';
import '../state/calendar_navigation_notifier.dart';
import '../state/calendar_toolbar_providers.dart';
import '../core/ui/adaptive.dart';
import '../core/ui/almanac_segmented_bar.dart';
import '../core/theme/almanac_motion.dart';
import '../core/ui/almanac_sheets.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_feedback.dart';
import '../notifications/event_reminder_service.dart';
import '../onboarding/onboarding_keys.dart';
import '../onboarding/onboarding_coach.dart';
import '../onboarding/onboarding_slides.dart';
import 'calendar_types.dart';
import 'event_lookup.dart';
import 'calendar_event_index.dart';
import 'event_time_utils.dart';
import 'calendar_entry_capabilities.dart';
import 'widgets/schedule_quick_actions_bar.dart';
import 'shift_quick_actions.dart';
import 'services/calendar_event_service.dart';
import '../data/events/recurrence_engine.dart';
import 'views/agenda_view.dart';
import 'views/kanban/kanban_day_board.dart';
import 'views/month_view.dart';
import 'views/week_view.dart';
import 'views/year_view.dart';
import 'widgets/chrome/date_cell.dart';
import 'widgets/week/week_hour_axis.dart';
import 'widgets/chrome/calendar_period_swipe.dart';
import 'widgets/chrome/calendar_grid_panel.dart';
import 'widgets/chrome/calendar_toolbar.dart';
import 'widgets/chrome/calendar_top_nav_bar.dart';
import '../profiles/settings_sheet.dart';
import '../inbox/inbox_sheet_body.dart';
import '../state/inbox_attention_providers.dart';
import '../state/session_pending_providers.dart';
import 'widgets/forms/create_event_dialog.dart';
import '../booking/booking_offer.dart';
import '../booking/booking_offer_form_sheet.dart';
import '../booking/ydb_offer_booking_service.dart';
import 'services/calendar_event_lock_guard.dart';
import '../finance/savings_goal_types.dart';
import '../finance/savings_goals_sheet.dart';
import '../schedules/work_schedule_sheet.dart';
import 'event_profile_visual.dart';
import 'widgets/chrome/calendar_create_bar.dart';
import 'widgets/chrome/calendar_entry_kind_selector.dart';
import 'widgets/chrome/create_hub_sheet.dart';
import 'widgets/chrome/planning_workspace.dart';
import '../profiles/space_booking_setup_sheet.dart';
import '../cloud/cloud_features.dart';
import '../cloud/firebase_bootstrap.dart';
import '../cloud/space_quota.dart';
import '../cloud/space_author.dart';
import '../cloud/space_types.dart';
import '../cloud/space_sync_service.dart';
import '../cloud/space_slot_projection.dart';
import 'widgets/chrome/day_date_actions_sheet.dart';
import 'widgets/chrome/day_events_sheet.dart';
import 'widgets/chrome/event_preview_sheet.dart';
import 'widgets/forms/edit_event_dialog.dart';
import 'widgets/event_list_item.dart';
import 'widgets/chrome/responsive_calendar_wrapper.dart';
import 'widgets/week/week_day_column.dart';
import 'widgets/week/week_grid_slot.dart';

part 'calendar_screen_actions.dart';
part 'calendar_active_view.dart';

/// Экран календаря: навигация, загрузка событий и переключение видов.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

enum _ChromePage {
  calendar,
  settings,
  inbox,
  createEvent,
  dayEvents,
  viewEvent,
  planning,
  bookingSetup,
}

class _CreateEventPageArgs {
  const _CreateEventPageArgs({
    required this.date,
    required this.existingEvents,
    required this.kind,
    this.initialStartTime,
    this.initialEndTime,
    this.initialUndated = false,
    this.duplicateFrom,
  });

  final DateTime date;
  final List<AppEvent> existingEvents;
  final CalendarEntryKind kind;
  final TimeOfDay? initialStartTime;
  final TimeOfDay? initialEndTime;
  final bool initialUndated;
  final AppEvent? duplicateFrom;
}

class _ViewEventPageArgs {
  const _ViewEventPageArgs({
    required this.event,
    required this.activeProfileId,
    this.onSave,
    this.onDelete,
    this.onRevertOverride,
    this.onEditSavings,
    this.onEventUpdated,
    this.onDuplicate,
    this.existingEvents = const [],
    this.allowDelete = true,
    this.allowRevertOverride = false,
    this.profileLabel,
    this.profileSeedColor,
    this.startInEdit = false,
    this.allowEdit = true,
    this.acquireEditLock,
    this.releaseEditLock,
    this.actionLabel,
    this.onAction,
  });

  final AppEvent event;
  final String activeProfileId;
  final EditEventSaveCallback? onSave;
  final Future<void> Function(AppEvent event)? onDelete;
  final Future<void> Function(AppEvent event)? onRevertOverride;
  final VoidCallback? onEditSavings;
  final ValueChanged<AppEvent>? onEventUpdated;
  final Future<void> Function(AppEvent event)? onDuplicate;
  final List<AppEvent> existingEvents;
  final bool allowDelete;
  final bool allowRevertOverride;
  final String? profileLabel;
  final Color? profileSeedColor;
  final bool startInEdit;
  final bool allowEdit;
  final Future<bool> Function()? acquireEditLock;
  final Future<void> Function()? releaseEditLock;
  final String? actionLabel;
  final Future<void> Function()? onAction;
}

class _CalendarScreenState extends ConsumerState<CalendarScreen>
    with _CalendarScreenActions {
  var _page = _ChromePage.calendar;
  var _settingsSegment = SettingsSegment.profile;
  var _planningSegment = PlanningSegment.schedule;
  var _bookingSetupTab = BookingSetupTab.service;
  final _scheduleSheetKey = GlobalKey<WorkScheduleSheetState>();
  final _savingsSheetKey = GlobalKey<SavingsGoalsSheetState>();
  final _bookingSetupKey = GlobalKey<SpaceBookingSetupSheetState>();
  var _embeddedFormOpen = false;
  ValueNotifier<Color?>? _settingsDraftAccent;
  _CreateEventPageArgs? _createEventArgs;
  GlobalKey<CreateEventDialogState>? _createEventKey;
  var _createEventKind = CalendarEntryKind.event;
  DateTime? _createEventDate;
  var _createEventUndated = false;
  var _createDateNavDirection = 0;
  DateTime? _dayEventsDate;
  _ViewEventPageArgs? _viewEventArgs;
  GlobalKey<EventPreviewSheetState>? _viewEventKey;
  var _viewEventEditing = false;
  var _returnToDayEvents = false;
  var _returnToInbox = false;
  String? _openingViewEventId;
  var _onboardingPrompted = false;
  int? _onboardingIndex;
  CalendarMode? _onboardingRestoreMode;
  bool? _onboardingRestoreBoard;
  final _onboardingChromeKey = GlobalKey();

  bool get _settingsOpen => _page == _ChromePage.settings;
  bool get _inboxOpen => _page == _ChromePage.inbox;
  bool get _createEventOpen => _page == _ChromePage.createEvent;
  bool get _dayEventsOpen => _page == _ChromePage.dayEvents;
  bool get _viewEventOpen => _page == _ChromePage.viewEvent;
  bool get _planningOpen => _page == _ChromePage.planning;
  bool get _bookingSetupOpen => _page == _ChromePage.bookingSetup;
  bool get _dayChromeOpen =>
      _createEventOpen || _dayEventsOpen || _viewEventOpen;
  bool get _overlayOpen => _page != _ChromePage.calendar;

  @override
  void initState() {
    super.initState();
    EventReminderService.pendingEventId.addListener(_openPendingReminder);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openPendingReminder();
      unawaited(_maybeShowOnboarding());
    });
  }

  Future<void> _maybeShowOnboarding() async {
    if (!mounted || _onboardingPrompted) return;
    final store = ref.read(localDataStoreProvider);
    if (store.onboardingSeen) return;
    if (EventReminderService.pendingEventId.value != null) return;
    _onboardingPrompted = true;
    _captureOnboardingRestore();
    setState(() => _onboardingIndex = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyOnboardingStep(0);
    });
  }

  void _captureOnboardingRestore() {
    _onboardingRestoreMode = ref.read(calendarNavigationProvider).mode;
    _onboardingRestoreBoard = ref.read(localDataStoreProvider).agendaBoard;
  }

  void _startOnboardingFromSettings() {
    _onboardingPrompted = true;
    _captureOnboardingRestore();
    _commitSettingsDraft();
    setState(() {
      _clearCreateEventPage();
      _clearDayEventsPage();
      _clearViewEventPage();
      _returnToDayEvents = false;
      _returnToInbox = false;
      _embeddedFormOpen = false;
      _page = _ChromePage.calendar;
      _onboardingIndex = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyOnboardingStep(0);
    });
  }

  void _applyOnboardingStep(int index) {
    final slides = onboardingSlides(AppLocalizations.of(context));
    if (index < 0 || index >= slides.length) return;
    final slide = slides[index];
    final nav = ref.read(calendarNavigationProvider.notifier);
    final store = ref.read(localDataStoreProvider);
    if (slide.mode != null &&
        ref.read(calendarNavigationProvider).mode != slide.mode) {
      nav.setMode(slide.mode!);
    }
    if (slide.agendaBoard != null && store.agendaBoard != slide.agendaBoard) {
      store.setAgendaBoard(slide.agendaBoard!);
      ref.read(weekGridPrefsRevisionProvider.notifier).state++;
    }
    switch (slide.chrome) {
      case OnboardingChrome.calendar:
        if (_overlayOpen) _closeOverlay();
      case OnboardingChrome.inbox:
        if (!_inboxOpen) _openInbox();
      case OnboardingChrome.settings:
        if (!_settingsOpen) _openSettings(SettingsSegment.profile);
    }
  }

  void _nextOnboarding() {
    final last = onboardingSlides(AppLocalizations.of(context)).length - 1;
    final current = _onboardingIndex;
    if (current == null) return;
    if (current >= last) {
      _endOnboarding();
      return;
    }
    final next = current + 1;
    setState(() => _onboardingIndex = next);
    _applyOnboardingStep(next);
  }

  void _endOnboarding() {
    final store = ref.read(localDataStoreProvider);
    store.markOnboardingSeen();
    if (_onboardingRestoreMode != null) {
      ref
          .read(calendarNavigationProvider.notifier)
          .setMode(_onboardingRestoreMode!);
    }
    if (_onboardingRestoreBoard != null &&
        store.agendaBoard != _onboardingRestoreBoard) {
      store.setAgendaBoard(_onboardingRestoreBoard!);
      ref.read(weekGridPrefsRevisionProvider.notifier).state++;
    }
    _onboardingRestoreMode = null;
    _onboardingRestoreBoard = null;
    if (_overlayOpen) {
      _closeOverlay();
    }
    if (_onboardingIndex != null) {
      setState(() => _onboardingIndex = null);
    }
  }

  @override
  void dispose() {
    EventReminderService.pendingEventId.removeListener(_openPendingReminder);
    _settingsDraftAccent?.dispose();
    super.dispose();
  }

  void _commitSettingsDraft() {
    final color = _settingsDraftAccent?.value;
    if (color == null) return;
    ref.read(contextProfilesProvider.notifier).updateTheme(accentColor: color);
    _settingsDraftAccent?.value = null;
  }

  void _clearCreateEventPage() {
    _createEventArgs = null;
    _createEventKey = null;
    _createEventKind = CalendarEntryKind.event;
    _createEventDate = null;
    _createEventUndated = false;
    _createDateNavDirection = 0;
  }

  void _clearDayEventsPage() {
    _dayEventsDate = null;
  }

  void _clearViewEventPage() {
    _viewEventArgs = null;
    _viewEventKey = null;
    _viewEventEditing = false;
    _openingViewEventId = null;
  }

  void _openPlanning([PlanningSegment segment = PlanningSegment.schedule]) {
    _commitSettingsDraft();
    setState(() {
      _clearCreateEventPage();
      _clearDayEventsPage();
      _clearViewEventPage();
      _returnToDayEvents = false;
      _returnToInbox = false;
      _page = _ChromePage.planning;
      _planningSegment = segment;
      _embeddedFormOpen = false;
    });
  }

  void _openBookingSetup() {
    _commitSettingsDraft();
    setState(() {
      _clearCreateEventPage();
      _clearDayEventsPage();
      _clearViewEventPage();
      _returnToDayEvents = false;
      _returnToInbox = false;
      _page = _ChromePage.bookingSetup;
      _bookingSetupTab = BookingSetupTab.service;
      _embeddedFormOpen = false;
    });
  }

  void _openSettings([SettingsSegment segment = SettingsSegment.profile]) {
    _settingsDraftAccent ??= ValueNotifier<Color?>(null);
    setState(() {
      _clearCreateEventPage();
      _clearDayEventsPage();
      _clearViewEventPage();
      _returnToDayEvents = false;
      _returnToInbox = false;
      _page = _ChromePage.settings;
      _settingsSegment = segment;
      _embeddedFormOpen = false;
    });
  }

  void _openInbox() {
    _commitSettingsDraft();
    ref.read(pendingBookingsProvider.notifier).refresh();
    refreshRemoteSessionPending(ref);
    setState(() {
      _clearCreateEventPage();
      _clearDayEventsPage();
      _clearViewEventPage();
      _returnToDayEvents = false;
      _returnToInbox = false;
      _page = _ChromePage.inbox;
    });
  }

  Future<void> _openIncomingFromInbox(AppEvent event) async {
    ref.read(localDataStoreProvider).markInboxEventSeen(event.id);
    bumpInboxAttention(ref);
    if (!mounted) return;
    setState(() {
      _clearCreateEventPage();
      _clearDayEventsPage();
      _clearViewEventPage();
      _returnToDayEvents = false;
      _returnToInbox = false;
      _embeddedFormOpen = false;
      _page = _ChromePage.calendar;
    });
    ref
        .read(calendarNavigationProvider.notifier)
        .selectDate(event.start.toLocal());
    await _viewEvent(event);
  }

  void _setEmbeddedFormOpen(bool open) {
    if (_embeddedFormOpen == open) return;
    setState(() => _embeddedFormOpen = open);
  }

  bool get _liveEmbeddedFormOpen =>
      _embeddedFormOpen ||
      (_bookingSetupKey.currentState?.isFormOpen ?? false) ||
      (_scheduleSheetKey.currentState?.isFormOpen ?? false) ||
      (_savingsSheetKey.currentState?.isFormOpen ?? false);

  String _bookingSetupBarLabel(AppLocalizations l10n) {
    final creating = _bookingSetupKey.currentState?.isCreateWizard ?? false;
    if (creating && _bookingSetupTab != BookingSetupTab.form) {
      return l10n.next;
    }
    return l10n.done;
  }

  Future<void> _submitEmbeddedForm() async {
    if (_bookingSetupOpen) {
      await _bookingSetupKey.currentState?.submitForm();
      return;
    }
    await _scheduleSheetKey.currentState?.submitForm();
    await _savingsSheetKey.currentState?.submitForm();
  }

  void _closeEmbeddedForm() {
    if (_bookingSetupOpen) {
      _bookingSetupKey.currentState?.closeForm();
      return;
    }
    _scheduleSheetKey.currentState?.closeForm();
    _savingsSheetKey.currentState?.closeForm();
  }

  /// Проверено 2026-11-03: не менять без явного запроса.
  void _toggleInbox() {
    if (_inboxOpen) {
      _closeOverlay();
      return;
    }
    _openInbox();
  }

  void _showCreateEventPage(_CreateEventPageArgs args) {
    _commitSettingsDraft();
    final fromInbox = _page == _ChromePage.inbox || _returnToInbox;
    final fromDay =
        !fromInbox &&
        (_page == _ChromePage.dayEvents ||
            (_returnToDayEvents && _dayEventsDate != null));
    setState(() {
      _clearViewEventPage();
      if (!fromDay) _clearDayEventsPage();
      _returnToDayEvents = fromDay;
      _returnToInbox = fromInbox;
      _page = _ChromePage.createEvent;
      _createEventArgs = args;
      _createEventKind = args.kind;
      _createEventDate = DateTime(
        args.date.year,
        args.date.month,
        args.date.day,
      );
      _createEventUndated = args.initialUndated;
      _createDateNavDirection = 0;
      _createEventKey = GlobalKey<CreateEventDialogState>();
    });
  }

  void _closeOverlay() {
    _commitSettingsDraft();
    if ((_viewEventOpen || _createEventOpen) && _returnToInbox) {
      setState(() {
        _clearCreateEventPage();
        _clearViewEventPage();
        _page = _ChromePage.inbox;
        _returnToInbox = false;
      });
      return;
    }
    if ((_viewEventOpen || _createEventOpen) &&
        _returnToDayEvents &&
        _dayEventsDate != null) {
      setState(() {
        _clearCreateEventPage();
        _clearViewEventPage();
        _page = _ChromePage.dayEvents;
      });
      return;
    }
    setState(() {
      _clearCreateEventPage();
      _clearDayEventsPage();
      _clearViewEventPage();
      _returnToDayEvents = false;
      _returnToInbox = false;
      _embeddedFormOpen = false;
      _page = _ChromePage.calendar;
    });
  }

  void _openDayEventsPage(DateTime date) {
    _commitSettingsDraft();
    setState(() {
      _clearCreateEventPage();
      _clearViewEventPage();
      _returnToInbox = false;
      _page = _ChromePage.dayEvents;
      _dayEventsDate = DateTime(date.year, date.month, date.day);
      _createDateNavDirection = 0;
    });
  }

  bool _shouldOpenViewEvent(String eventId, {required bool startInEdit}) {
    if (_openingViewEventId == eventId) return false;
    if (_viewEventOpen && _viewEventArgs?.event.id == eventId) {
      if (startInEdit && !_viewEventEditing) {
        unawaited(_viewEventKey?.currentState?.beginEdit());
      }
      return false;
    }
    _openingViewEventId = eventId;
    return true;
  }

  void _endOpeningViewEvent(String eventId) {
    if (_openingViewEventId == eventId) _openingViewEventId = null;
  }

  void _openViewEventPage(_ViewEventPageArgs args) {
    if (_viewEventOpen &&
        _viewEventArgs?.event.id == args.event.id &&
        _viewEventEditing == args.startInEdit) {
      return;
    }
    _commitSettingsDraft();
    final fromInbox = _page == _ChromePage.inbox || _returnToInbox;
    final fromDay =
        !fromInbox &&
        (_page == _ChromePage.dayEvents ||
            (_returnToDayEvents && _dayEventsDate != null));
    setState(() {
      _clearCreateEventPage();
      if (!fromDay) _clearDayEventsPage();
      _page = _ChromePage.viewEvent;
      _viewEventArgs = args;
      _viewEventKey = GlobalKey<EventPreviewSheetState>();
      _viewEventEditing = args.startInEdit;
      _returnToDayEvents = fromDay;
      _returnToInbox = fromInbox;
    });
  }

  void _closeViewEvent() => _closeOverlay();

  String _viewEventBarLabel(AppLocalizations l10n) {
    final args = _viewEventArgs;
    if (_viewEventEditing) return l10n.done;
    if (args?.actionLabel != null) return args!.actionLabel!;
    if (args?.allowEdit == true) return l10n.edit;
    return l10n.done;
  }

  Future<void> _onViewEventBarPressed() async {
    final args = _viewEventArgs;
    final preview = _viewEventKey?.currentState;
    if (_viewEventEditing) {
      await preview?.submit();
      return;
    }
    if (args?.onAction != null) {
      await args!.onAction!();
      return;
    }
    if (args?.allowEdit == true) {
      if (preview == null) {
        return;
      }
      await preview.beginEdit();
      return;
    }
    _closeOverlay();
  }

  void _toggleSettings() {
    if (_settingsOpen) {
      _closeOverlay();
    } else {
      _openSettings();
    }
  }

  Widget _buildCreateEventWorkspace() {
    final args = _createEventArgs;
    if (args == null) return const SizedBox.shrink();
    return CreateEventDialog(
      key: _createEventKey,
      embedded: true,
      onClose: _closeViewEvent,
      date: _createEventDate ?? args.date,
      existingEvents: args.existingEvents,
      initialKind: _createEventKind,
      onKindChanged: (kind) {
        if (_createEventKind == kind) return;
        setState(() => _createEventKind = kind);
      },
      onScheduleChanged: (startDate, isUndated) {
        final next = DateTime(startDate.year, startDate.month, startDate.day);
        if (_createEventDate == next && _createEventUndated == isUndated) {
          return;
        }
        final current = _createEventDate;
        final direction = current == null
            ? 0
            : next.isAfter(current)
            ? 1
            : next.isBefore(current)
            ? -1
            : 0;
        setState(() {
          _createEventDate = next;
          _createEventUndated = isUndated;
          _createDateNavDirection = direction;
        });
      },
      initialStartTime: args.initialStartTime,
      initialEndTime: args.initialEndTime,
      initialUndated: args.initialUndated,
      duplicateFrom: args.duplicateFrom,
      onPersist: _persistCreatedEvent,
    );
  }

  Widget _buildDayEventsWorkspace() {
    final date = _dayEventsDate;
    if (date == null) return const SizedBox.shrink();
    final activeProfileId = ref.read(activeProfileIdProvider);
    final access = ref.read(activeProfileAccessProvider);
    return DayEventsSheet(
      date: date,
      activeProfileId: activeProfileId,
      embedded: true,
      onViewEvent: _viewEvent,
      onEditEvent: _viewEvent,
      onDeleteEvent: access.canDeleteEvents ? _deleteEvent : (_) async => false,
      onCreateEvent: () => unawaited(_createEvent(date)),
      onEventUpdated: access.canEditEvents ? _updateEvent : null,
      onShiftQuickAction: access.canManageSchedules
          ? _applyShiftQuickAction
          : null,
    );
  }

  Widget _buildViewEventWorkspace() {
    final args = _viewEventArgs;
    if (args == null) return const SizedBox.shrink();
    return EventPreviewSheet(
      key: _viewEventKey,
      embedded: true,
      onClose: _closeViewEvent,
      onEditingChanged: (editing) {
        if (_viewEventEditing == editing) return;
        setState(() => _viewEventEditing = editing);
      },
      event: args.event,
      activeProfileId: args.activeProfileId,
      onSave: args.onSave,
      onDelete: args.onDelete,
      onRevertOverride: args.onRevertOverride,
      onEditSavings: args.onEditSavings,
      onEventUpdated: args.onEventUpdated,
      onDuplicate: args.onDuplicate,
      existingEvents: args.existingEvents,
      allowDelete: args.allowDelete,
      allowRevertOverride: args.allowRevertOverride,
      profileLabel: args.profileLabel,
      profileSeedColor: args.profileSeedColor,
      startInEdit: args.startInEdit,
      allowEdit: args.allowEdit,
      acquireEditLock: args.acquireEditLock,
      releaseEditLock: args.releaseEditLock,
      actionLabel: args.actionLabel,
      onAction: args.onAction,
    );
  }

  DateTime? get _overlayDay {
    if (_createEventOpen) return _createEventDate;
    if (_dayEventsOpen) return _dayEventsDate;
    if (_viewEventOpen) {
      final event = _viewEventArgs?.event;
      if (event == null || event.isUndated) return null;
      return DateTime(event.start.year, event.start.month, event.start.day);
    }
    return null;
  }

  void _shiftCreateDate(int days) {
    final now = DateTime.now();
    final current = _overlayDay ?? DateTime(now.year, now.month, now.day);
    final next = DateTime(
      current.year,
      current.month,
      current.day,
    ).add(Duration(days: days));
    setState(() {
      _createDateNavDirection = days >= 0 ? 1 : -1;
      if (_createEventOpen) {
        _createEventDate = next;
        _createEventUndated = false;
      } else if (_dayEventsOpen) {
        _dayEventsDate = next;
      } else if (_viewEventOpen) {
        _clearViewEventPage();
        _dayEventsDate = next;
        _page = _ChromePage.dayEvents;
      }
    });
  }

  void _openPendingReminder() {
    final id = EventReminderService.pendingEventId.value;
    if (id == null || !mounted) return;
    EventReminderService.pendingEventId.value = null;
    unawaited(_openPushEvent(id));
  }

  Future<void> _openPushEvent(String eventId) async {
    setState(() {
      _clearCreateEventPage();
      _clearDayEventsPage();
      _clearViewEventPage();
      _returnToDayEvents = false;
      _returnToInbox = false;
      _embeddedFormOpen = false;
      _page = _ChromePage.calendar;
    });
    await _openEventById(eventId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final nav = ref.watch(calendarNavigationProvider);
    final navNotifier = ref.read(calendarNavigationProvider.notifier);
    final eventsState = ref.watch(calendarEventsProvider);
    final displayEvents = ref.watch(filteredCalendarEventsProvider);
    final activeProfileId = ref.watch(activeProfileIdProvider);
    final visibleProfileIds = ref.watch(visibleProfileIdsProvider);
    final profilesState = ref.watch(contextProfilesProvider);
    final colorFilter = ref.watch(eventColorFilterProvider);
    final profileNamesById = profilesState.isSplitView
        ? {for (final p in profilesState.profiles) p.id: p.name}
        : const <String, String>{};
    final profileSeedColors = profilesState.isSplitView
        ? {for (final p in profilesState.profiles) p.id: p.seedColor}
        : const <String, Color>{};
    final visibleSchedules = _visibleSchedules();
    final store = ref.watch(localDataStoreProvider);
    ref.watch(weekGridPrefsRevisionProvider);
    final weekHourZoomLevel = ref.watch(weekHourZoomLevelProvider);
    ref.watch(eventLocksRevisionProvider);
    final lockedByOtherEventIds = {
      for (final lock in ref.read(eventLockServiceProvider).cachedActive)
        if (ref.read(eventLockServiceProvider).isLockedByOther(lock.eventId))
          lock.eventId,
    };

    ref.listen<PlanningSegment?>(planningWorkspaceRequestProvider, (
      previous,
      next,
    ) {
      if (next == null) return;
      _openPlanning(next);
      ref.read(planningWorkspaceRequestProvider.notifier).state = null;
    });
    ref.listen<bool>(bookingSetupWorkspaceRequestProvider, (previous, next) {
      if (!next) return;
      _openBookingSetup();
      ref.read(bookingSetupWorkspaceRequestProvider.notifier).state = false;
    });

    final access = ref.watch(activeProfileAccessProvider);
    final toolbarViewState = ref.watch(calendarToolbarViewStateProvider);
    final idleViewOnly =
        access.isSharedViewOnly &&
        !_overlayOpen &&
        !_createEventOpen &&
        !_viewEventOpen &&
        !_dayEventsOpen &&
        !_planningOpen &&
        !_embeddedFormOpen;
    final createBarLabel = _createBarLabel(context, l10n, nav.mode, access);
    final tourSlides = onboardingSlides(l10n);
    final tourIndex = _onboardingIndex;
    return PopScope(
      canPop: !_overlayOpen && _onboardingIndex == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_onboardingIndex != null) {
          _endOnboarding();
          return;
        }
        if (_overlayOpen) _closeOverlay();
      },
      child: Scaffold(
        body: AlmanacLoadingOverlay(
          visible: _isBusy,
          message: l10n.loading,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: AlmanacDecor.scaffoldGradient(
                Theme.of(context).colorScheme,
              ),
            ),
            child: ResponsiveCalendarWrapper(
              child: SafeArea(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Column(
                      key: _onboardingChromeKey,
                      children: [
                        CalendarTopNavBar(
                          title: _createEventOpen
                              ? (_createEventUndated
                                    ? l10n.undatedEntryLabel
                                    : l10n.dayHeaderTitle(
                                        _createEventDate ?? nav.selectedDate,
                                      ))
                              : _dayEventsOpen && _dayEventsDate != null
                              ? l10n.dayHeaderTitle(_dayEventsDate!)
                              : _viewEventOpen
                              ? (_viewEventArgs?.event.isUndated == true
                                    ? l10n.undatedEntryLabel
                                    : l10n.dayHeaderTitle(
                                        _overlayDay ?? nav.selectedDate,
                                      ))
                              : nav.headerTitle(
                                  l10n,
                                  agendaBoard: store.agendaBoard,
                                  weekStart: nav.mode == CalendarMode.week
                                      ? toolbarViewState?.weekViewportStart
                                      : null,
                                  weekVisibleDays: nav.mode == CalendarMode.week
                                      ? toolbarViewState?.weekVisibleDays
                                      : null,
                                ),
                          navDirection: _dayChromeOpen
                              ? _createDateNavDirection
                              : nav.navDirection,
                          onPrevious: _dayChromeOpen
                              ? () => _shiftCreateDate(-1)
                              : _onPreviousPeriod,
                          onNext: _dayChromeOpen
                              ? () => _shiftCreateDate(1)
                              : _onNextPeriod,
                          previousTooltip: _dayChromeOpen
                              ? l10n.previousDay
                              : null,
                          nextTooltip: _dayChromeOpen ? l10n.nextDay : null,
                          onOpenSettings: _toggleSettings,
                          onManageProfiles: () =>
                              _openSettings(SettingsSegment.profile),
                          settingsOpen: _settingsOpen,
                          onOpenInbox: _toggleInbox,
                          inboxOpen: _inboxOpen,
                          enableTitleSwipe: _dayChromeOpen,
                        ),
                        AlmanacGap.sm,
                        CalendarToolbar(
                          mode: nav.mode,
                          onModeChanged: (mode) {
                            if (_inboxOpen) _closeOverlay();
                            navNotifier.setMode(mode);
                          },
                          events: eventsState.events,
                          agendaBoard: store.agendaBoard,
                          inboxOpen: _inboxOpen,
                          switcher: _bookingSetupOpen
                              ? (_embeddedFormOpen
                                    ? BookingSetupTabBar(
                                        selected: _bookingSetupTab,
                                        onChanged: (value) {
                                          setState(
                                            () => _bookingSetupTab = value,
                                          );
                                        },
                                      )
                                    : AlmanacSegmentedBar<String>(
                                        values: const ['booking'],
                                        selected: 'booking',
                                        onChanged: (_) {},
                                        labelOf: (_) => l10n.bookingSetupTitle,
                                      ))
                              : _planningOpen
                              ? PlanningSegmentBar(
                                  selected: _planningSegment,
                                  onChanged: (value) {
                                    setState(() => _planningSegment = value);
                                  },
                                )
                              : _settingsOpen
                              ? SettingsSegmentBar(
                                  values: SettingsSheet.segmentsFor(),
                                  selected: _settingsSegment,
                                  onChanged: (value) {
                                    setState(() => _settingsSegment = value);
                                  },
                                )
                              : _createEventOpen
                              ? CalendarEntryKindSelector(
                                  value: _createEventKind,
                                  onChanged: (kind) {
                                    setState(() => _createEventKind = kind);
                                  },
                                )
                              : _dayEventsOpen
                              ? AlmanacSegmentedBar<String>(
                                  values: const ['day'],
                                  selected: 'day',
                                  onChanged: (_) {},
                                  labelOf: (_) => l10n.eventsForSelectedDate,
                                )
                              : _viewEventOpen
                              ? AlmanacSegmentedBar<String>(
                                  values: const ['event'],
                                  selected: 'event',
                                  onChanged: (_) {},
                                  labelOf: (_) => l10n.viewEntryTitleForKind(
                                    _viewEventArgs?.event.kind ??
                                        CalendarEntryKind.event,
                                  ),
                                )
                              : null,
                          hideCalendarActions: _overlayOpen,
                        ),
                        AlmanacGap.md,
                        Expanded(
                          child: _bookingSetupOpen
                              ? CalendarGridPanel(
                                  key: const ValueKey(
                                    'booking-setup-workspace',
                                  ),
                                  expanded: true,
                                  showWeekdayHeader: false,
                                  padding: EdgeInsets.zero,
                                  child: SpaceBookingSetupSheet(
                                    key: _bookingSetupKey,
                                    embedded: true,
                                    tab: _bookingSetupTab,
                                    onTabChanged: (tab) {
                                      setState(() => _bookingSetupTab = tab);
                                    },
                                    onFormOpenChanged:
                                        (open, {required bool editing}) {
                                          _setEmbeddedFormOpen(open);
                                        },
                                  ),
                                )
                              : _planningOpen
                              ? CalendarGridPanel(
                                  key: const ValueKey('planning-workspace'),
                                  expanded: true,
                                  showWeekdayHeader: false,
                                  padding: EdgeInsets.zero,
                                  child: PlanningWorkspaceBody(
                                    segment: _planningSegment,
                                    scheduleSheetKey: _scheduleSheetKey,
                                    savingsSheetKey: _savingsSheetKey,
                                    onFormOpenChanged:
                                        (open, {required bool editing}) {
                                          _setEmbeddedFormOpen(open);
                                        },
                                  ),
                                )
                              : _settingsOpen
                              ? CalendarGridPanel(
                                  key: const ValueKey('settings-workspace'),
                                  expanded: true,
                                  showWeekdayHeader: false,
                                  padding: EdgeInsets.zero,
                                  child: KeyedSubtree(
                                    key: OnboardingKeys.settingsBody,
                                    child: SettingsSheet(
                                      embedded: true,
                                      draftAccent: _settingsDraftAccent,
                                      segment: _settingsSegment,
                                      onSegmentChanged: (value) {
                                        setState(
                                          () => _settingsSegment = value,
                                        );
                                      },
                                      onOpenHintsTour:
                                          _startOnboardingFromSettings,
                                    ),
                                  ),
                                )
                              : _inboxOpen
                              ? CalendarGridPanel(
                                  key: const ValueKey('inbox-workspace'),
                                  expanded: true,
                                  showWeekdayHeader: false,
                                  padding: EdgeInsets.zero,
                                  child: KeyedSubtree(
                                    key: OnboardingKeys.inboxBody,
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        AlmanacSpacing.sm,
                                        AlmanacSpacing.sm,
                                        AlmanacSpacing.sm,
                                        AlmanacSpacing.md,
                                      ),
                                      child: InboxSheetBody(
                                        onCreateUndated: () => unawaited(
                                          _createEntryForDate(
                                            DateTime.now(),
                                            kind: CalendarEntryKind.note,
                                            initialUndated: true,
                                          ),
                                        ),
                                        onOpenEvent: (event) =>
                                            unawaited(_viewEvent(event)),
                                        onOpenIncoming: (event) => unawaited(
                                          _openIncomingFromInbox(event),
                                        ),
                                        onOpenBookingRequest: (request) =>
                                            unawaited(
                                              _openIncomingFromInbox(
                                                _eventFromBookingRequest(
                                                  request,
                                                ),
                                              ),
                                            ),
                                        onCancelBookingRequest: (request) =>
                                            unawaited(
                                              _confirmAndCancelSpaceBooking(
                                                _eventFromBookingRequest(
                                                  request,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ),
                                )
                              : _createEventOpen
                              ? CalendarGridPanel(
                                  key: const ValueKey('create-event-workspace'),
                                  expanded: true,
                                  showWeekdayHeader: false,
                                  padding: EdgeInsets.zero,
                                  child: _buildCreateEventWorkspace(),
                                )
                              : _dayEventsOpen
                              ? CalendarGridPanel(
                                  key: const ValueKey('day-events-workspace'),
                                  expanded: true,
                                  showWeekdayHeader: false,
                                  padding: EdgeInsets.zero,
                                  child: CalendarPeriodSwipeDetector(
                                    onPrevious: () => _shiftCreateDate(-1),
                                    onNext: () => _shiftCreateDate(1),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        AlmanacSpacing.sm,
                                        AlmanacSpacing.sm,
                                        AlmanacSpacing.sm,
                                        AlmanacSpacing.md,
                                      ),
                                      child: _buildDayEventsWorkspace(),
                                    ),
                                  ),
                                )
                              : _viewEventOpen
                              ? CalendarGridPanel(
                                  key: const ValueKey('view-event-workspace'),
                                  expanded: true,
                                  showWeekdayHeader: false,
                                  padding: EdgeInsets.zero,
                                  child: _buildViewEventWorkspace(),
                                )
                              : KeyedSubtree(
                                  key: OnboardingKeys.body,
                                  child: CalendarPeriodSwipeDetector(
                                    onPrevious: _onPreviousPeriod,
                                    onNext: _onNextPeriod,
                                    enabled:
                                        !eventsState.hasError &&
                                        !(nav.mode == CalendarMode.week &&
                                            DateCellLayout.useWeekCarousel(
                                              context.almanacWidth,
                                            )),
                                    child: eventsState.hasError
                                        ? AlmanacErrorPanel(
                                            message: l10n.loadCalendarError,
                                            retryLabel: l10n.retry,
                                            onRetry: _refreshEvents,
                                          )
                                        : AnimatedSwitcher(
                                            duration: AlmanacDurations.smooth,
                                            switchInCurve: AlmanacCurves.enter,
                                            switchOutCurve: AlmanacCurves.exit,
                                            layoutBuilder: (currentChild, _) {
                                              return currentChild ??
                                                  const SizedBox.shrink();
                                            },
                                            transitionBuilder: (child, animation) {
                                              return almanacCalendarViewTransition(
                                                child,
                                                animation,
                                                direction: nav.navDirection,
                                              );
                                            },
                                            child: KeyedSubtree(
                                              key: ValueKey(
                                                _calendarActiveViewKey(
                                                  nav: nav,
                                                  activeProfileId:
                                                      activeProfileId,
                                                  visibleProfileIds:
                                                      visibleProfileIds,
                                                  agendaBoard:
                                                      store.agendaBoard,
                                                ),
                                              ),
                                              child: _withWeekSlotShortcuts(
                                                child: _CalendarActiveView(
                                                  mode: nav.mode,
                                                  focusedMonth:
                                                      nav.focusedMonth,
                                                  selectedDate:
                                                      nav.selectedDate,
                                                  events: displayEvents,
                                                  activeProfileId:
                                                      activeProfileId,
                                                  schedules: visibleSchedules,
                                                  colorFilter: colorFilter,
                                                  profileNamesById:
                                                      profileNamesById,
                                                  profileSeedColors:
                                                      profileSeedColors,
                                                  onDateSelected:
                                                      _onDateSelected,
                                                  onSelectedDateInWeekChanged:
                                                      navNotifier.selectDate,
                                                  onDateLongPress:
                                                      _onDateLongPress,
                                                  onMonthSelected:
                                                      navNotifier.selectMonth,
                                                  onEditEvent: _viewEvent,
                                                  onViewEvent: _viewEvent,
                                                  onDeleteEvent:
                                                      access.canDeleteEvents
                                                      ? _deleteEvent
                                                      : (_) async => false,
                                                  onDuplicateEvent:
                                                      access.canEditEvents
                                                      ? _duplicateEvent
                                                      : null,
                                                  onEventUpdated:
                                                      access.canEditEvents
                                                      ? _updateEvent
                                                      : null,
                                                  onEventsUpdated:
                                                      access.canEditEvents
                                                      ? _updateEvents
                                                      : null,
                                                  onShiftQuickAction:
                                                      access.canManageSchedules
                                                      ? _applyShiftQuickAction
                                                      : null,
                                                  onWeekEventMoved:
                                                      access.canEditEvents
                                                      ? _moveWeekEvent
                                                      : null,
                                                  onWeekEventResized:
                                                      access.canEditEvents
                                                      ? _resizeWeekEvent
                                                      : null,
                                                  onMoveEventToDate:
                                                      access.canEditEvents
                                                      ? _moveWeekEvent
                                                      : null,
                                                  onRefresh: () async =>
                                                      _refreshEvents(),
                                                  scrollToTodayNonce:
                                                      nav.scrollToTodayNonce,
                                                  weekVisibleDays:
                                                      store.weekVisibleDays,
                                                  weekHourPaddingBefore: store
                                                      .weekHourPaddingBefore,
                                                  weekHourPaddingAfter: store
                                                      .weekHourPaddingAfter,
                                                  weekHourZoomLevel:
                                                      weekHourZoomLevel,
                                                  onWeekHourZoomLevelChanged:
                                                      (level) {
                                                        ref
                                                            .read(
                                                              weekHourZoomLevelProvider
                                                                  .notifier,
                                                            )
                                                            .setValue(level);
                                                      },
                                                  lockedByOtherEventIds:
                                                      lockedByOtherEventIds,
                                                  agendaBoard:
                                                      store.agendaBoard,
                                                  navDirection:
                                                      nav.navDirection,
                                                  selectedSlot:
                                                      _weekSelectedSlot,
                                                  onSelectedSlotChanged:
                                                      access.isSharedViewOnly
                                                      ? null
                                                      : (slot) {
                                                          setState(
                                                            () =>
                                                                _weekSelectedSlot =
                                                                    slot,
                                                          );
                                                        },
                                                ),
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                        ),
                        KeyedSubtree(
                          key: OnboardingKeys.createBar,
                          child: CalendarCreateBar(
                            enabled: !idleViewOnly,
                            prominent: idleViewOnly
                                ? false
                                : _createEventOpen ||
                                      _dayEventsOpen ||
                                      _viewEventOpen ||
                                      _planningOpen ||
                                      _bookingSetupOpen ||
                                      _embeddedFormOpen ||
                                      !_overlayOpen,
                            onPressed: () {
                              if (idleViewOnly) return;
                              final liveForm = _liveEmbeddedFormOpen;
                              if (liveForm) {
                                unawaited(_submitEmbeddedForm());
                                return;
                              }
                              if (_createEventOpen) {
                                unawaited(
                                  _createEventKey?.currentState?.submit() ??
                                      Future<void>.value(),
                                );
                                return;
                              }
                              if (_viewEventOpen) {
                                unawaited(_onViewEventBarPressed());
                                return;
                              }
                              if (_dayEventsOpen) {
                                if (access.isSharedViewOnly) return;
                                final date = _dayEventsDate;
                                if (date == null) return;
                                unawaited(_createEvent(date));
                                return;
                              }
                              if (_overlayOpen) {
                                _closeOverlay();
                                return;
                              }
                              final slot = _weekSelectedSlot;
                              final date =
                                  nav.mode == CalendarMode.month ||
                                      nav.mode == CalendarMode.year
                                  ? nav.selectedDate
                                  : slot?.date;
                              unawaited(
                                _createEvent(
                                  date,
                                  slot?.startTime,
                                  slot?.endTime,
                                ),
                              );
                            },
                            label: idleViewOnly
                                ? l10n.calendarViewOnlyBar
                                : _createEventOpen
                                ? l10n.done
                                : _viewEventOpen
                                ? _viewEventBarLabel(l10n)
                                : _dayEventsOpen
                                ? (access.canBookOnly
                                      ? l10n.bookAppointmentAction
                                      : access.isSharedViewOnly
                                      ? l10n.calendarViewOnlyBar
                                      : l10n.addEvent)
                                : _bookingSetupOpen && _liveEmbeddedFormOpen
                                ? _bookingSetupBarLabel(l10n)
                                : _overlayOpen
                                ? l10n.done
                                : createBarLabel,
                            icon:
                                idleViewOnly ||
                                    (access.isSharedViewOnly && _dayEventsOpen)
                                ? null
                                : _dayEventsOpen || !_overlayOpen
                                ? Icons.add_rounded
                                : null,
                            onClear:
                                _embeddedFormOpen ||
                                    _dayChromeOpen ||
                                    _planningOpen ||
                                    _bookingSetupOpen
                                ? () {
                                    final liveForm = _liveEmbeddedFormOpen;
                                    if (liveForm) {
                                      _closeEmbeddedForm();
                                      return;
                                    }
                                    _closeOverlay();
                                  }
                                : _overlayOpen || _weekSelectedSlot == null
                                ? null
                                : () =>
                                      setState(() => _weekSelectedSlot = null),
                            clearTooltip:
                                _dayChromeOpen ||
                                    _planningOpen ||
                                    _bookingSetupOpen ||
                                    _embeddedFormOpen
                                ? l10n.closeTooltip
                                : null,
                          ),
                        ),
                      ],
                    ),
                    if (tourIndex != null)
                      Positioned.fill(
                        child: OnboardingCoachOverlay(
                          slide: tourSlides[tourIndex],
                          index: tourIndex,
                          count: tourSlides.length,
                          chromeKey: _onboardingChromeKey,
                          onSkip: _endOnboarding,
                          onNext: _nextOnboarding,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
