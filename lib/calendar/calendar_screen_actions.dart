part of 'calendar_screen.dart';

mixin _CalendarScreenActions on ConsumerState<CalendarScreen> {
  bool _isBusy = false;
  WeekGridSlot? _weekSelectedSlot;
  Future<void> _eventWrites = Future.value();
  int _eventWriteGeneration = 0;

  CalendarEventService _eventService() {
    return CalendarEventService(
      eventRepository: ref.read(eventRepositoryProvider),
      combinedRepository: ref.read(combinedEventRepositoryProvider),
      activeProfileId: ref.read(activeProfileIdProvider),
    );
  }

  CalendarEventLockGuard _lockGuard() {
    return CalendarEventLockGuard(
      locks: ref.read(eventLockServiceProvider),
      onChanged: () => ref.read(eventLocksRevisionProvider.notifier).state++,
    );
  }

  YdbOfferBookingService _ydbBooking() {
    return YdbOfferBookingService(
      events: _eventService(),
      lockGuard: _lockGuard(),
    );
  }

  ProfileAccess _accessForEvent(AppEvent event) {
    final state = ref.read(contextProfilesProvider);
    final profileId = event.contextProfileId;
    if (profileId != null) {
      for (final profile in state.profiles) {
        if (profile.id == profileId) return profile.access;
      }
    }
    return state.active.access;
  }

  Future<bool> _isLockedByOther(AppEvent event) {
    return _lockGuard().isLockedByOther(
      event: event,
      needsLocks: _accessForEvent(event).needsEventLocks,
    );
  }

  Future<bool> _blockIfLocked(AppEvent event) async {
    if (!await _isLockedByOther(event)) return false;
    if (mounted) {
      AlmanacFeedback.showError(
        context,
        AppLocalizations.of(context).eventLockedByOther,
      );
    }
    return true;
  }

  void _refreshEvents() {
    ref.read(calendarEventsProvider.notifier).reload();
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  List<CyclicWorkSchedule> _visibleSchedules() {
    final scheduleRepo = ref.read(cyclicWorkScheduleRepositoryProvider);
    final visible = ref.read(visibleProfileIdsProvider);
    final result = <CyclicWorkSchedule>[];
    for (final profileId in visible) {
      result.addAll(scheduleRepo.getForProfile(profileId));
    }
    return result;
  }

  void _showDayDateActions(DateTime date) {
    final access = ref.read(activeProfileAccessProvider);
    unawaited(
      DayDateActionsSheet.show(
        context: context,
        date: date,
        canCreate: access.canCreateEvents || access.canBookOnly,
        onCreate: () {
          ref.read(calendarNavigationProvider.notifier).selectDate(date);
          unawaited(_createEvent(date));
        },
        onViewDay: () {
          ref.read(calendarNavigationProvider.notifier).selectDate(date);
          _showDaySheet(date);
        },
        onOpenWeek: () {
          ref.read(calendarNavigationProvider.notifier).openWeekView(date);
        },
      ),
    );
  }

  void _onDateLongPress(DateTime date) {
    _showDayDateActions(date);
  }

  void _onDateSelected(DateTime date) {
    final nav = ref.read(calendarNavigationProvider);
    final navNotifier = ref.read(calendarNavigationProvider.notifier);
    if (nav.mode == CalendarMode.month) {
      if (isSameCalendarDay(nav.selectedDate, date)) {
        _showDaySheet(date);
      } else {
        navNotifier.selectDate(date);
      }
      return;
    }
    if (nav.mode == CalendarMode.year) {
      navNotifier.selectMonth(date);
      return;
    }
    if (nav.mode == CalendarMode.week) {
      if (isSameCalendarDay(nav.selectedDate, date)) {
        _showDaySheet(date);
        return;
      }
      navNotifier.selectDate(date);
      if (_weekSelectedSlot != null && !_weekSelectedSlot!.isOnDate(date)) {
        setState(() => _weekSelectedSlot = null);
      }
      return;
    }
    navNotifier.selectDate(date);
  }

  void _showDaySheet(DateTime date) {
    (this as _CalendarScreenState)._openDayEventsPage(date);
  }

  Future<void> _openEventById(String eventId) async {
    AppEvent? found = _lookupEvent(eventId);
    if (found == null) {
      await _pullVisibleCloudSpaces();
      found = _lookupEvent(eventId);
    }
    if (found == null || !mounted) return;
    ref
        .read(calendarNavigationProvider.notifier)
        .selectDate(found.start.toLocal());
    await _viewEvent(found);
  }

  AppEvent? _lookupEvent(String eventId) {
    final profiles = ref.read(contextProfilesProvider).profiles;
    return findEventAcrossProfiles(
      repository: ref.read(eventRepositoryProvider),
      profileIds: {
        ...ref.read(visibleProfileIdsProvider),
        for (final profile in profiles) profile.id,
      },
      eventId: eventId,
      visibleEvents: ref.read(calendarEventsProvider).events,
    );
  }

  Future<void> _pullVisibleCloudSpaces() async {
    if (!isRemoteSpaceCloudReady()) return;
    final cloud = ref.read(spaceCloudProvider);
    final months = spaceSyncMonths(
      subscribed: ref.read(almanacEntitlementProvider).isOwnerSubscribed,
    );
    final sync = SpaceSyncService(
      cloud: cloud,
      events: ref.read(eventRepositoryProvider),
      store: ref.read(localDataStoreProvider),
    );
    Object? syncError;
    try {
      await sync.flushPending(
        profiles: ref.read(contextProfilesProvider).profiles,
        onQuota: () {
          ref.read(spaceQuotaNoticeProvider.notifier).state = true;
        },
      );
    } catch (error) {
      syncError = error;
    }
    for (final profile in ref.read(contextProfilesProvider).profiles) {
      if (profile.kind == ProfileKind.personal) continue;
      try {
        await sync.pullSpace(profile, months: months);
      } catch (error) {
        syncError ??= error;
      }
    }
    if (syncError != null && mounted) {
      AlmanacFeedback.showSpaceSyncError(context, syncError);
    }
    if (mounted) _refreshEvents();
  }

  Future<void> _viewEvent(AppEvent event, {bool startInEdit = false}) async {
    if (!mounted) return;
    if (SpaceSlotProjection.isCloudSlot(event)) {
      _openBookingSlotEvent(event);
      return;
    }
    final screen = this as _CalendarScreenState;
    if (!screen._shouldOpenViewEvent(event.id, startInEdit: startInEdit)) {
      return;
    }
    try {
      await _viewEventBody(event, startInEdit: startInEdit);
    } finally {
      screen._endOpeningViewEvent(event.id);
    }
  }

  Future<void> _viewEventBody(
    AppEvent event, {
    bool startInEdit = false,
  }) async {
    if (!mounted) return;
    final activeProfileId = ref.read(activeProfileIdProvider);
    final access = _accessForEvent(event);
    final activeAccess = ref.read(activeProfileAccessProvider);
    final l10n = AppLocalizations.of(context);
    final profilesState = ref.read(contextProfilesProvider);
    final profileId = event.contextProfileId;
    String? profileLabel;
    Color? profileSeedColor;
    if (profileId != null &&
        isForeignProfileEvent(event, activeProfileId) &&
        profilesState.isSplitView) {
      for (final profile in profilesState.profiles) {
        if (profile.id == profileId) {
          profileLabel = profile.name;
          profileSeedColor = profile.seedColor;
          break;
        }
      }
    }

    final needsLock = access.needsEventLocks;
    final locks = ref.read(eventLockServiceProvider);
    final guard = _lockGuard();
    if (needsLock) {
      await locks.refreshActive();
      if (!mounted) return;
      ref.read(eventLocksRevisionProvider.notifier).state++;
    }
    if (!mounted) return;
    final lockedByOther = needsLock && locks.isLockedByOther(event.id);
    final ownBooking = BookingOfferEvents.isBookedBy(
      event,
      profileId: activeProfileId,
      guestName: profilesState.active.name,
    );
    final ownSpaceBooking =
        event.entrySource == CalendarEntrySource.booking &&
        event.authorId != null &&
        event.authorId == ref.read(spaceCloudProvider).currentUserId;
    String? actionLabel;
    Future<void> Function()? onAction;
    if (activeAccess.canBookOnly &&
        event.entrySource == CalendarEntrySource.bookingOffer) {
      actionLabel = l10n.bookThisSlot;
      onAction = () async {
        await _bookYdbOffer(event, alreadyConfirmed: true);
        if (mounted) (this as _CalendarScreenState)._closeOverlay();
      };
    } else if (ownSpaceBooking ||
        (activeAccess.canCreateBookingSlots &&
            event.entrySource == CalendarEntrySource.booking)) {
      actionLabel = l10n.cancelBooking;
      onAction = () async {
        final cancelled = await _confirmAndCancelSpaceBooking(event);
        if (cancelled && mounted) {
          (this as _CalendarScreenState)._closeOverlay();
        }
      };
    } else if (activeAccess.canCancelOwnBooking && ownBooking) {
      actionLabel = l10n.cancelBooking;
      onAction = () async {
        final cancelled = await _cancelOwnBooking(event);
        if (cancelled && mounted) {
          (this as _CalendarScreenState)._closeOverlay();
        }
      };
    }

    final screen = this as _CalendarScreenState;
    if (!mounted || screen._openingViewEventId != event.id) return;
    screen._openViewEventPage(
      _ViewEventPageArgs(
        event: _eventWithOwnerBookingAnswers(event, access),
        activeProfileId: activeProfileId,
        profileLabel: profileLabel,
        profileSeedColor: profileSeedColor,
        onEventUpdated: access.canEditEvents ? _updateEvent : null,
        onEditSavings: event.isSavingsGoal ? () => _editEvent(event) : null,
        onDuplicate: access.canEditEvents && !event.isSavingsGoal
            ? _duplicateEvent
            : null,
        existingEvents: event.isSavingsGoal
            ? const []
            : _eventService().conflictMasters(),
        allowDelete:
            event.capabilities.showDeleteInEditor &&
            access.canDeleteEvents &&
            !lockedByOther,
        allowRevertOverride:
            event.capabilities.canRevertOverride && access.canEditEvents,
        allowEdit: access.canEditEvents && !lockedByOther,
        onSave: event.isSavingsGoal || !access.canEditEvents || lockedByOther
            ? null
            : _persistEditedEvent(event),
        onDelete: event.isSavingsGoal || lockedByOther
            ? null
            : _deleteEditedEvent(event),
        onRevertOverride: event.isSavingsGoal
            ? null
            : _revertEditedEvent(event),
        startInEdit: startInEdit && access.canEditEvents && !lockedByOther,
        acquireEditLock: needsLock && access.canEditEvents
            ? () async {
                final result = await guard.acquire(event.id);
                return result.acquired;
              }
            : null,
        releaseEditLock: needsLock && access.canEditEvents
            ? () => guard.release(event.id)
            : null,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
  }

  Future<void> _duplicateEvent(AppEvent source) async {
    final day = source.start.toLocal();
    final date = DateTime(day.year, day.month, day.day);
    await _createEntryForDate(date, kind: source.kind, duplicateFrom: source);
  }

  EditEventSaveCallback _persistEditedEvent(AppEvent original) {
    return (
      updated, {
      recurrenceScope = RecurrenceEditScope.wholeSeries,
    }) async {
      final service = _eventService();
      final l10n = AppLocalizations.of(context);
      try {
        service.persistEditedEvent(
          original: original,
          updated: updated,
          recurrenceScope: recurrenceScope,
        );
        if (mounted) _refreshEvents();
      } catch (error) {
        if (mounted) {
          AlmanacFeedback.showError(context, l10n.eventSaveFailed(error));
        }
        rethrow;
      }
    };
  }

  Future<void> Function(AppEvent)? _deleteEditedEvent(AppEvent event) {
    if (!event.capabilities.showDeleteInEditor) return null;
    return (target) async {
      final l10n = AppLocalizations.of(context);
      try {
        await _performDelete(target);
      } catch (error) {
        if (mounted) {
          AlmanacFeedback.showError(context, l10n.eventDeleteFailed(error));
        }
        rethrow;
      }
    };
  }

  Future<void> Function(AppEvent)? _revertEditedEvent(AppEvent event) {
    if (!event.capabilities.canRevertOverride) return null;
    return (target) async {
      final l10n = AppLocalizations.of(context);
      try {
        _eventService().revertScheduleOverride(target);
        if (mounted) _refreshEvents();
      } catch (error) {
        if (mounted) {
          AlmanacFeedback.showError(context, l10n.eventDeleteFailed(error));
        }
        rethrow;
      }
    };
  }

  Future<void> _editEvent(AppEvent event) async {
    if (!_accessForEvent(event).canEditEvents) {
      await _viewEvent(event);
      return;
    }
    if (event.isSavingsGoal) {
      final goal = _findSavingsGoal(event);
      if (goal == null || !mounted) return;
      await SavingsGoalsSheet.openGoalForm(context, ref, existing: goal);
      if (mounted) _refreshEvents();
      return;
    }

    final service = _eventService();
    final caps = event.capabilities;
    final needsLock = _accessForEvent(event).needsEventLocks;
    final guard = _lockGuard();
    if (needsLock) {
      final result = await guard.acquire(event.id);
      if (!result.acquired) {
        if (!mounted) return;
        AlmanacFeedback.showError(
          context,
          AppLocalizations.of(context).eventLockedByOther,
        );
        await _viewEvent(event);
        return;
      }
    }

    if (!mounted) {
      if (needsLock) await guard.release(event.id);
      return;
    }

    try {
      await EditEventDialog.show(
        context: context,
        event: event,
        existingEvents: service.conflictMasters(),
        allowDelete: caps.showDeleteInEditor,
        allowRevertOverride: caps.canRevertOverride,
        onSave: _persistEditedEvent(event),
        onRevertOverride: _revertEditedEvent(event),
        onDelete: _deleteEditedEvent(event),
      );
    } finally {
      if (needsLock) {
        await guard.release(event.id);
      }
    }
  }

  void _moveWeekEvent(
    AppEvent event,
    DateTime targetDate, [
    TimeOfDay? startTime,
    int intervalIndex = 0,
  ]) {
    if (!_accessForEvent(event).canEditEvents) return;
    if (event.isSavingsGoal) {
      _moveSavingsGoal(event, targetDate);
      return;
    }

    final l10n = AppLocalizations.of(context);
    final nav = ref.read(calendarNavigationProvider);
    final navNotifier = ref.read(calendarNavigationProvider.notifier);
    final currentWeekStart = CalendarNavigationState.weekStartMonday(
      nav.selectedDate,
    );
    final targetWeekStart = CalendarNavigationState.weekStartMonday(targetDate);

    unawaited(
      _runBusy(() async {
        if (await _blockIfLocked(event)) return;
        try {
          _eventService().movePersonalEventToDateTime(
            event: event,
            targetDate: targetDate,
            startTime: startTime,
            intervalIndex: intervalIndex,
          );
          if (targetWeekStart != currentWeekStart) {
            navNotifier.selectDate(targetDate);
          }
          if (mounted) {
            _refreshEvents();
            AlmanacFeedback.showSuccess(context, l10n.eventTimeUpdated);
          }
        } catch (error) {
          if (!mounted) return;
          AlmanacFeedback.showError(context, l10n.eventSaveFailed(error));
        }
      }),
    );
  }

  void _resizeWeekEvent(
    AppEvent event,
    int startMinutes,
    int endMinutes, [
    int intervalIndex = 0,
  ]) {
    if (!_accessForEvent(event).canEditEvents) return;
    if (!event.isTimed || !event.capabilities.canMoveOnWeekGrid) return;

    final l10n = AppLocalizations.of(context);
    unawaited(
      _runBusy(() async {
        if (await _blockIfLocked(event)) return;
        try {
          _eventService().resizePersonalEvent(
            event: event,
            startMinutes: startMinutes,
            endMinutes: endMinutes,
            intervalIndex: intervalIndex,
          );
          if (mounted) _refreshEvents();
        } catch (error) {
          if (!mounted) return;
          AlmanacFeedback.showError(context, l10n.eventSaveFailed(error));
        }
      }),
    );
  }

  SavingsGoal? _findSavingsGoal(AppEvent event) {
    final profileId =
        event.contextProfileId ?? ref.read(contextProfilesProvider).active.id;
    final goals = ref
        .read(savingsGoalRepositoryProvider)
        .getForProfile(profileId);
    for (final goal in goals) {
      if (goal.id == event.id) return goal;
    }
    return null;
  }

  void _moveSavingsGoal(AppEvent event, DateTime targetDate) {
    final goal = _findSavingsGoal(event);
    if (goal == null) return;

    final day = DateTime(targetDate.year, targetDate.month, targetDate.day);
    if (event.isOnDate(day)) return;

    final nav = ref.read(calendarNavigationProvider);
    final navNotifier = ref.read(calendarNavigationProvider.notifier);
    final currentWeekStart = CalendarNavigationState.weekStartMonday(
      nav.selectedDate,
    );
    final targetWeekStart = CalendarNavigationState.weekStartMonday(targetDate);

    unawaited(
      _runBusy(() async {
        ref
            .read(savingsGoalRepositoryProvider)
            .update(
              profileId: goal.profileId,
              goal: goal.copyWith(targetDate: day),
            );
        ref.read(savingsGoalsVersionProvider.notifier).state++;
        if (targetWeekStart != currentWeekStart) {
          navNotifier.selectDate(targetDate);
        }
        if (mounted) _refreshEvents();
      }),
    );
  }

  Future<bool> _deleteSavingsGoal(AppEvent event) async {
    final goal = _findSavingsGoal(event);
    if (goal == null) return false;

    final l10n = AppLocalizations.of(context);
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.deleteSavingsGoalTitle,
      message: l10n.deleteSavingsGoalConfirm,
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.deleteEvent,
      destructive: true,
    );

    if (confirmed != true) return false;

    ref
        .read(savingsGoalRepositoryProvider)
        .delete(profileId: goal.profileId, goalId: goal.id);
    ref.read(savingsGoalsVersionProvider.notifier).state++;
    if (mounted) _refreshEvents();
    return true;
  }

  Future<bool> _deleteEvent(AppEvent event) async {
    if (event.isSavingsGoal) {
      return _deleteSavingsGoal(event);
    }
    if (!_accessForEvent(event).canDeleteEvents) return false;
    if (await _blockIfLocked(event)) return false;
    if (!mounted) return false;

    final l10n = AppLocalizations.of(context);
    final caps = event.capabilities;

    if (!caps.canDelete) {
      if (!mounted) return false;
      AlmanacFeedback.showError(
        context,
        caps.canRevertOverride
            ? l10n.scheduleOverrideDeleteHint
            : l10n.scheduleEventDeleteHint,
      );
      return false;
    }
    final releaseSlot =
        event.entrySource == CalendarEntrySource.booking &&
        _accessForEvent(event).canReleaseBooking;
    final closeOffer = event.entrySource == CalendarEntrySource.bookingOffer;
    final deletesSeries = event.hasRecurrence || event.isRecurrenceOccurrence;
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: releaseSlot
          ? l10n.releaseBookingTitle
          : closeOffer
          ? l10n.closeBookingSlotTitle
          : l10n.deleteEvent,
      message: releaseSlot
          ? l10n.releaseBookingConfirm
          : closeOffer
          ? l10n.closeBookingSlotConfirm
          : deletesSeries
          ? l10n.deleteRecurringEventConfirm
          : l10n.deleteEventConfirm,
      cancelLabel: l10n.cancel,
      confirmLabel: releaseSlot
          ? l10n.releaseBookingTitle
          : closeOffer
          ? l10n.closeBookingSlotTitle
          : l10n.deleteEvent,
      destructive: true,
    );

    if (confirmed != true) return false;

    await _performDelete(event);
    return true;
  }

  Future<void> _performDelete(AppEvent event) async {
    final l10n = AppLocalizations.of(context);
    await _runBusy(() async {
      await AlmanacFeedback.runGuarded(context, () async {
        if (event.entrySource == CalendarEntrySource.booking) {
          final cancelled = await _cancelSpaceBookingEvent(event);
          if (!cancelled) return;
        } else {
          _eventService().deletePersonalEvent(event);
          await AttachmentStorage.deleteEventAttachments(event.id);
        }
        if (mounted) _refreshEvents();
      }, errorPrefix: l10n.eventDeleteError);
    });
  }

  void _onPreviousPeriod() {
    final nav = ref.read(calendarNavigationProvider);
    final notifier = ref.read(calendarNavigationProvider.notifier);
    if (nav.mode == CalendarMode.agenda &&
        ref.read(localDataStoreProvider).agendaBoard) {
      notifier.previousDay();
      return;
    }
    notifier.previousPeriod();
  }

  void _onNextPeriod() {
    final nav = ref.read(calendarNavigationProvider);
    final notifier = ref.read(calendarNavigationProvider.notifier);
    if (nav.mode == CalendarMode.agenda &&
        ref.read(localDataStoreProvider).agendaBoard) {
      notifier.nextDay();
      return;
    }
    notifier.nextPeriod();
  }

  Future<void> _updateEvent(AppEvent updated) async {
    if (!_accessForEvent(updated).canEditEvents) return;
    if (await _blockIfLocked(updated)) return;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    await _runBusy(() async {
      await AlmanacFeedback.runGuarded(context, () async {
        final service = _eventService();
        if (updated.capabilities.editsCreateScheduleOverride) {
          service.saveScheduleOverride(source: updated, updated: updated);
        } else {
          service.updatePersonalEvent(source: updated, updated: updated);
        }
        if (mounted) _refreshEvents();
      }, errorPrefix: l10n.eventUpdateError);
    });
  }

  Future<void> _updateEvents(List<AppEvent> updated) async {
    if (updated.isEmpty) return;
    final writable = [
      for (final event in updated)
        if (_accessForEvent(event).canEditEvents) event,
    ];
    if (writable.isEmpty) return;
    for (final event in writable) {
      if (!_accessForEvent(event).needsEventLocks) continue;
      if (!_lockGuard().locks.isLockedByOther(event.id)) continue;
      if (mounted) {
        AlmanacFeedback.showError(
          context,
          AppLocalizations.of(context).eventLockedByOther,
        );
      }
      return;
    }
    ref.read(calendarEventsProvider.notifier).applyLocalEventUpdates(writable);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final generation = ++_eventWriteGeneration;
    _eventWrites = _eventWrites.then((_) async {
      if (!mounted) return;
      try {
        await AlmanacFeedback.runGuarded(context, () async {
          final service = _eventService();
          for (final event in writable) {
            if (event.capabilities.editsCreateScheduleOverride) {
              service.saveScheduleOverride(source: event, updated: event);
            } else {
              service.updatePersonalEvent(source: event, updated: event);
            }
          }
          if (mounted && generation == _eventWriteGeneration) {
            _refreshEvents();
          }
        }, errorPrefix: l10n.eventUpdateError);
      } catch (_) {}
    });
  }

  Future<void> _applyShiftQuickAction(
    AppEvent event,
    ShiftQuickAction action, {
    int? overtimeMinutes,
  }) async {
    if (!_accessForEvent(event).canManageSchedules) return;
    final l10n = AppLocalizations.of(context);
    await _runBusy(() async {
      await AlmanacFeedback.runGuarded(context, () async {
        _eventService().applyShiftQuickAction(
          source: event,
          action: action,
          overtimeMinutes: overtimeMinutes,
        );
        if (mounted) _refreshEvents();
      }, errorPrefix: l10n.eventUpdateError);
    });
  }

  void _openBookingSlotEvent(AppEvent event) {
    unawaited(_bookSpaceGridSlot(event));
  }

  Future<void> _bookSpaceGridSlot(AppEvent event) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final spaceId = event.contextProfileId?.isNotEmpty == true
        ? event.contextProfileId!
        : ref.read(activeProfileIdProvider);
    final cloud = ref.read(spaceCloudProvider);
    var space = await cloud.spaceById(spaceId);
    if (!mounted) return;
    if (space == null) {
      AlmanacFeedback.showError(context, l10n.spaceCloudUnavailable);
      return;
    }
    try {
      space = await ensureBookingOpenForOwner(
        space: space,
        uid: cloud.currentUserId,
        open: () => cloud.setSpaceFlags(spaceId, bookingOpen: true),
      );
    } catch (error) {
      if (!mounted) return;
      if (isSpaceSubscriptionError(error)) {
        AlmanacFeedback.showError(context, l10n.bookingClosed);
        return;
      }
      AlmanacFeedback.showError(context, error.toString());
      return;
    }
    final services = await cloud.services(spaceId);
    if (!mounted) return;
    final service = SpaceSlotProjection.serviceForEvent(event, services);
    Map<String, String> fields = const {};
    final sessionFields = [
      if (service != null && service.formFields.isNotEmpty)
        ...service.formFields
      else
        for (final field in space.joinFields)
          SessionFormField(
            id: field.id,
            label: field.label,
            required: field.required,
          ),
    ];
    if (sessionFields.isNotEmpty) {
      final filled = await BookingOfferFormSheet.show(
        context: context,
        fields: sessionFields,
        guestName: ref.read(contextProfilesProvider).active.name,
      );
      if (!mounted || filled == null) return;
      fields = filled;
    }
    final serviceId = service?.id ?? 'service';
    try {
      final request = await cloud.bookSlot(
        spaceId: spaceId,
        serviceId: serviceId,
        start: event.start,
        end: event.end,
        fields: fields,
      );
      SpaceSyncService(
        cloud: cloud,
        events: ref.read(eventRepositoryProvider),
      ).persistBooking(
        spaceId: spaceId,
        request: request,
        formFields: sessionFields,
      );
      ref.invalidate(spaceRequestsProvider(spaceId));
      if (mounted) {
        _refreshEvents();
        AlmanacFeedback.showSuccess(context, l10n.bookingOfferBooked);
      }
    } catch (error) {
      if (!mounted) return;
      if (isSpaceQuotaError(error)) {
        ref.read(spaceQuotaNoticeProvider.notifier).state = true;
        AlmanacFeedback.showError(context, l10n.spaceCloudFull);
        return;
      }
      if (isSpaceSubscriptionError(error)) {
        AlmanacFeedback.showError(context, l10n.bookingClosed);
        return;
      }
      AlmanacFeedback.showError(context, error.toString());
    }
  }

  Future<void> _bookYdbOffer(
    AppEvent offer, {
    bool alreadyConfirmed = false,
  }) async {
    if (SpaceSlotProjection.isCloudSlot(offer)) {
      await _bookSpaceGridSlot(offer);
      return;
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final state = BookingOfferEvents.readState(offer);
    if (state.isFull) {
      AlmanacFeedback.showError(context, l10n.bookingOfferTaken);
      return;
    }
    if (await _blockIfLocked(offer)) return;
    if (!mounted) return;

    if (!alreadyConfirmed) {
      final confirmed = await showAlmanacConfirm(
        context: context,
        title: l10n.bookThisSlot,
        message: l10n.bookingOfferConfirm(BookingOfferEvents.timeLabel(offer)),
        confirmLabel: l10n.bookAppointmentAction,
        cancelLabel: l10n.cancel,
      );
      if (!mounted || confirmed != true) return;
    }

    final guest = ref.read(contextProfilesProvider).active;
    if (state.isBookedBy(guest.id, guestName: guest.name)) {
      AlmanacFeedback.showSuccess(context, l10n.bookingOfferBooked);
      return;
    }

    Map<String, String> fields = const {};
    if (state.formFields.isNotEmpty) {
      final filled = await BookingOfferFormSheet.show(
        context: context,
        fields: state.formFields,
        guestName: guest.name,
      );
      if (!mounted || filled == null) return;
      fields = filled;
    }

    final String profileId =
        offer.contextProfileId ?? ref.read(activeProfileIdProvider);
    final status = await _ydbBooking().book(
      offer: offer,
      guestProfileId: guest.id,
      guestName: YdbOfferBookingService.displayName(
        fields: fields,
        fallback: guest.name,
      ),
      fields: fields,
      workspaceProfileId: profileId,
      onEventsChanged: _refreshEvents,
    );
    if (!mounted) return;
    switch (status) {
      case YdbOfferBookStatus.booked:
        AlmanacFeedback.showSuccess(context, l10n.bookingOfferBooked);
      case YdbOfferBookStatus.alreadyBooked:
        AlmanacFeedback.showSuccess(context, l10n.bookingOfferBooked);
      case YdbOfferBookStatus.taken:
      case YdbOfferBookStatus.missing:
        AlmanacFeedback.showError(context, l10n.bookingOfferTaken);
      case YdbOfferBookStatus.locked:
        AlmanacFeedback.showError(context, l10n.eventLockedByOther);
    }
  }

  Future<bool> _cancelOwnBooking(AppEvent event) async {
    if (!mounted) return false;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.cancelBooking,
      message: l10n.cancelBookingConfirm,
      confirmLabel: l10n.cancelBooking,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!mounted || confirmed != true) return false;
    if (await _blockIfLocked(event)) return false;

    final String profileId =
        event.contextProfileId ?? ref.read(activeProfileIdProvider);
    final status = await _ydbBooking().cancelOwn(
      event: event,
      guestProfileId: ref.read(activeProfileIdProvider),
      workspaceProfileId: profileId,
      onEventsChanged: _refreshEvents,
    );
    if (!mounted) return false;
    switch (status) {
      case YdbOfferCancelStatus.cancelled:
        AlmanacFeedback.showSuccess(context, l10n.bookingCancelled);
        return true;
      case YdbOfferCancelStatus.locked:
        AlmanacFeedback.showError(context, l10n.eventLockedByOther);
        return false;
    }
  }

  Future<bool> _confirmAndCancelSpaceBooking(AppEvent event) async {
    if (!mounted) return false;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.cancelBooking,
      message: l10n.cancelBookingConfirm,
      confirmLabel: l10n.cancelBooking,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!mounted || confirmed != true) return false;
    return _cancelSpaceBookingEvent(event);
  }

  Future<bool> _cancelSpaceBookingEvent(AppEvent event) async {
    final requestId = AppEvent.bookingRequestId(event.id);
    if (requestId == null) return false;
    return _cancelSpaceBooking(
      spaceId: event.contextProfileId ?? ref.read(activeProfileIdProvider),
      requestId: requestId,
    );
  }

  AppEvent _eventWithOwnerBookingAnswers(AppEvent event, ProfileAccess access) {
    if (!access.canCreateBookingSlots) return event;
    if (event.entrySource != CalendarEntrySource.booking) return event;
    if ((event.notes ?? '').trim().isNotEmpty) return event;
    final requestId = AppEvent.bookingRequestId(event.id);
    if (requestId == null) return event;
    final spaceId = event.contextProfileId?.isNotEmpty == true
        ? event.contextProfileId!
        : ref.read(activeProfileIdProvider);
    final requests =
        ref.read(spaceRequestsProvider(spaceId)).valueOrNull ?? const [];
    SpaceBookingRequest? request;
    for (final item in requests) {
      if (item.id == requestId) {
        request = item;
        break;
      }
    }
    if (request == null) return event;
    final services =
        ref.read(spaceServicesProvider(spaceId)).valueOrNull ?? const [];
    final schema =
        SpaceSlotProjection.byId(services, request.serviceId)?.formFields ??
        const <SessionFormField>[];
    final text = _bookingAnswersText(request, schema);
    if (text.isEmpty) return event;
    return event.copyWith(notes: text);
  }

  String _bookingAnswersText(
    SpaceBookingRequest request,
    List<SessionFormField> schema,
  ) {
    final lines = <String>[];
    if (schema.isNotEmpty) {
      for (final field in schema) {
        final value = request.fields[field.id]?.trim() ?? '';
        if (value.isEmpty) continue;
        lines.add('${field.label}: $value');
      }
    }
    if (lines.isEmpty) {
      for (final entry in request.fields.entries) {
        final value = entry.value.trim();
        if (value.isEmpty) continue;
        lines.add('${entry.key}: $value');
      }
    }
    return lines.join('\n');
  }

  AppEvent _eventFromBookingRequest(SpaceBookingRequest request) {
    String hhmm(DateTime value) {
      final local = value.toLocal();
      return '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
    }

    final unknown = AppLocalizations.of(context).inboxUnknownAuthor;
    final services =
        ref.read(spaceServicesProvider(request.spaceId)).valueOrNull ??
        const [];
    final schema =
        SpaceSlotProjection.byId(services, request.serviceId)?.formFields ??
        const <SessionFormField>[];
    final answers = _bookingAnswersText(request, schema);
    return AppEvent(
      id: AppEvent.bookingEventId(request.id),
      dateTimeRange: DateTimeRange(start: request.start, end: request.end),
      title: memberDisplayName(request.fields, fallback: unknown),
      startTime: hhmm(request.start),
      endTime: hhmm(request.end),
      color: const Color(0xFF5A6B73),
      notes: answers.isEmpty ? null : answers,
      contextProfileId: request.spaceId,
      explicitEntrySource: CalendarEntrySource.booking,
      authorId: request.memberId,
      authorDisplayName: memberDisplayName(request.fields, fallback: unknown),
    );
  }

  Future<bool> _cancelSpaceBooking({
    required String spaceId,
    required String requestId,
  }) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(spaceCloudProvider)
          .cancelBooking(spaceId: spaceId, requestId: requestId);
      ref
          .read(eventRepositoryProvider)
          .deleteEvent(
            profileId: spaceId,
            eventId: AppEvent.bookingEventId(requestId),
          );
      ref.invalidate(spaceRequestsProvider(spaceId));
      if (mounted) {
        _refreshEvents();
        AlmanacFeedback.showSuccess(context, l10n.bookingCancelled);
      }
      return true;
    } catch (_) {
      if (mounted) {
        AlmanacFeedback.showError(context, l10n.eventDeleteError);
      }
      return false;
    }
  }

  List<AppEvent> _ydbOffersOnDate(DateTime date) {
    return ref
        .read(calendarEventsProvider)
        .events
        .where(
          (event) =>
              event.entrySource == CalendarEntrySource.bookingOffer &&
              BookingOfferEvents.isOnDate(event, date),
        )
        .toList();
  }

  Future<void> _bookExistingSession({DateTime? forDate}) async {
    final l10n = AppLocalizations.of(context);
    final selectedDate =
        forDate ?? ref.read(calendarNavigationProvider).selectedDate;
    final visible = ref.read(calendarEventsProvider).events;
    final cloudSlots = SpaceSlotProjection.cloudSlotsOnDate(
      events: visible,
      day: selectedDate,
    );
    if (cloudSlots.isNotEmpty) {
      AppEvent? slot = cloudSlots.length == 1 ? cloudSlots.first : null;
      slot ??= await showAlmanacSheet<AppEvent>(
        context: context,
        placement: AlmanacSheetPlacement.bottom,
        title: l10n.pickBookingSession,
        size: AlmanacPanelSize.hug,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in cloudSlots)
              ListTile(
                leading: const Icon(Icons.schedule_outlined),
                title: Text(item.title),
                subtitle: Text(BookingOfferEvents.timeLabel(item)),
                onTap: () => Navigator.pop(context, item),
              ),
          ],
        ),
      );
      if (!mounted || slot == null) return;
      await _bookSpaceGridSlot(slot);
      return;
    }

    final offers = _ydbOffersOnDate(selectedDate);
    if (offers.isNotEmpty) {
      AppEvent? offer = offers.length == 1 ? offers.first : null;
      offer ??= await showAlmanacSheet<AppEvent>(
        context: context,
        placement: AlmanacSheetPlacement.bottom,
        title: l10n.pickBookingSession,
        size: AlmanacPanelSize.hug,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in offers)
              ListTile(
                leading: const Icon(Icons.schedule_outlined),
                title: Text(item.title),
                subtitle: Text(BookingOfferEvents.timeLabel(item)),
                onTap: () => Navigator.pop(context, item),
              ),
          ],
        ),
      );
      if (!mounted || offer == null) return;
      await _bookYdbOffer(offer);
      return;
    }

    if (!mounted) return;
    final hasCloudSlots = visible.any(SpaceSlotProjection.isCloudSlot);
    AlmanacFeedback.showError(
      context,
      hasCloudSlots ? l10n.bookingMemberCreateHint : l10n.bookingNoSessionsYet,
    );
  }

  Future<void> _createEvent([
    DateTime? forDate,
    TimeOfDay? startTime,
    TimeOfDay? endTime,
  ]) async {
    final selectedDate =
        forDate ?? ref.read(calendarNavigationProvider).selectedDate;
    final access = ref.read(activeProfileAccessProvider);
    if (access.canBookOnly) {
      await _bookExistingSession(forDate: selectedDate);
      return;
    }
    if (!access.canCreateEvents) {
      if (mounted) {
        AlmanacFeedback.showError(
          context,
          access.isSharedViewOnly
              ? AppLocalizations.of(context).calendarViewOnlyHint
              : AppLocalizations.of(context).bookingMemberCreateHint,
        );
      }
      return;
    }
    final timedSlot = startTime != null;
    final extras =
        access.canManageSchedules ||
        access.canMutateLocalCalendarData ||
        access.canCreateBookingSlots ||
        (access.isOwner && access.isCollaborative);
    if (!timedSlot && extras) {
      final action = await CreateHubSheet.show(
        context: context,
        access: access,
      );
      if (!mounted || action == null) return;
      switch (action) {
        case CreateHubAction.event:
        case CreateHubAction.note:
        case CreateHubAction.checklist:
          await _createEntryForDate(
            selectedDate,
            kind: CreateHubSheet.entryKindOf(action)!,
            initialStartTime: startTime,
            initialEndTime: endTime,
          );
          return;
        case CreateHubAction.schedule:
          requestPlanningWorkspace(ref, PlanningSegment.schedule);
          return;
        case CreateHubAction.savings:
          requestPlanningWorkspace(ref, PlanningSegment.savings);
          return;
        case CreateHubAction.bookingSession:
          requestBookingSetupWorkspace(ref);
          return;
        case CreateHubAction.collaborativeSession:
          return;
      }
    }
    await _createEntryForDate(
      selectedDate,
      kind: CalendarEntryKind.event,
      initialStartTime: startTime,
      initialEndTime: endTime,
    );
  }

  Future<void> _createEntryForDate(
    DateTime date, {
    required CalendarEntryKind kind,
    TimeOfDay? initialStartTime,
    TimeOfDay? initialEndTime,
    bool initialUndated = false,
    AppEvent? duplicateFrom,
  }) async {
    (this as _CalendarScreenState)._showCreateEventPage(
      _CreateEventPageArgs(
        date: date,
        existingEvents: _eventService().conflictMasters(),
        kind: duplicateFrom?.kind ?? kind,
        initialStartTime: initialStartTime,
        initialEndTime: initialEndTime,
        initialUndated: initialUndated,
        duplicateFrom: duplicateFrom,
      ),
    );
  }

  Future<void> _pushCreatedSpaceEvent(AppEvent event, String profileId) async {
    final profiles = ref.read(contextProfilesProvider).profiles;
    ContextProfile? profile;
    for (final item in profiles) {
      if (item.id == profileId) profile = item;
    }
    profile ??= ref.read(contextProfilesProvider).active;
    try {
      await SpaceSyncService(
        cloud: ref.read(spaceCloudProvider),
        events: ref.read(eventRepositoryProvider),
        store: ref.read(localDataStoreProvider),
      ).pushEvent(
        profile: profile,
        event: event,
        onQuota: () {
          ref.read(spaceQuotaNoticeProvider.notifier).state = true;
          if (mounted) {
            AlmanacFeedback.showError(
              context,
              AppLocalizations.of(context).spaceCloudFull,
            );
          }
        },
      );
    } catch (error) {
      if (mounted) AlmanacFeedback.showSpaceSyncError(context, error);
    }
  }

  Future<void> _persistCreatedEvent(AppEvent event) async {
    final l10n = AppLocalizations.of(context);
    try {
      final String profileId =
          event.contextProfileId ?? ref.read(activeProfileIdProvider);
      ref
          .read(contextProfilesProvider.notifier)
          .ensureProfileVisible(profileId);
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
      final stamped = stampSpaceAuthor(
        event: event,
        uid: cloudUid,
        members: members,
      );
      _eventService().createPersonalEvent(
        stamped,
        ProfileScopedEventRepository(
          ref.read(eventRepositoryProvider),
          profileId,
        ),
      );
      await _pushCreatedSpaceEvent(stamped, profileId);
      if (mounted) {
        setState(() => _weekSelectedSlot = null);
        _refreshEvents();
      }
    } catch (error) {
      if (mounted) {
        AlmanacFeedback.showError(context, l10n.eventCreateFailed(error));
      }
      rethrow;
    }
  }

  Widget _withWeekSlotShortcuts({required Widget child}) {
    final slot = _weekSelectedSlot;
    return CallbackShortcuts(
      bindings: {
        if (slot != null) ...{
          const SingleActivator(LogicalKeyboardKey.escape): () {
            setState(() => _weekSelectedSlot = null);
          },
          const SingleActivator(LogicalKeyboardKey.enter): () {
            unawaited(_createEvent(slot.date, slot.startTime, slot.endTime));
          },
          const SingleActivator(LogicalKeyboardKey.arrowUp): () {
            _nudgeWeekSlot(minutes: -kWeekTimeSnapMinutes);
          },
          const SingleActivator(LogicalKeyboardKey.arrowDown): () {
            _nudgeWeekSlot(minutes: kWeekTimeSnapMinutes);
          },
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
            _nudgeWeekSlot(days: -1);
          },
          const SingleActivator(LogicalKeyboardKey.arrowRight): () {
            _nudgeWeekSlot(days: 1);
          },
        },
      },
      child: Focus(
        autofocus: slot != null,
        canRequestFocus: slot != null,
        child: child,
      ),
    );
  }

  void _nudgeWeekSlot({int minutes = 0, int days = 0}) {
    final slot = _weekSelectedSlot;
    if (slot == null) return;
    setState(() {
      _weekSelectedSlot = slot.movedTo(
        date: slot.date.add(Duration(days: days)),
        startMinutes: slot.startMinutes + minutes,
      );
    });
  }

  String? _createBarLabel(
    BuildContext context,
    AppLocalizations l10n,
    CalendarMode mode,
    ProfileAccess access,
  ) {
    if (access.isSharedViewOnly) {
      return l10n.calendarViewOnlyBar;
    }
    if (access.canBookOnly) {
      return l10n.bookAppointmentAction;
    }
    if (mode == CalendarMode.week && _weekSelectedSlot != null) {
      final slot = _weekSelectedSlot!;
      final mat = MaterialLocalizations.of(context);
      final range =
          '${mat.formatTimeOfDay(slot.startTime)} – ${mat.formatTimeOfDay(slot.endTime)}';
      return l10n.createBarSlotLabel(range);
    }
    return null;
  }
}
