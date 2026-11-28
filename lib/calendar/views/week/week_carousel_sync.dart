part of '../week_view.dart';

/// Camera driver. Walks [WeekSession] in layer order:
/// layout/window → reveal → drop slot → toolbar.
extension _WeekCarouselSync on _WeekCalendarViewState {
  List<DateTime> _displayDatesForSelected() {
    if (_carousel) return _session.dates;
    return _wideWeekDates();
  }

  /// Wide 3-day window stays put on grid/slot taps; arrows rebase to selected.
  List<DateTime> _wideWeekDates() {
    if (_visibleDays != 3) {
      return WeekCalendarView.visibleSpanDates(
        widget.selectedDate,
        _visibleDays,
      );
    }
    final start = calendarDayKey(_wideSpanStart);
    return List.generate(
      3,
      (index) => calendarDayKey(start.add(Duration(days: index))),
    );
  }

  void _syncWideSpan({required bool fromGrid}) {
    if (_visibleDays != 3) {
      _wideSpanStart = calendarDayKey(widget.selectedDate);
      return;
    }
    final inSpan = _wideWeekDates().any(
      (date) => isSameCalendarDay(date, widget.selectedDate),
    );
    if (fromGrid && inSpan) return;
    _wideSpanStart = calendarDayKey(widget.selectedDate);
  }

  int _selectedDateIndex([List<DateTime>? displayDates]) {
    final dates = displayDates ?? _displayDatesForSelected();
    final index = dates.indexWhere(
      (date) => isSameCalendarDay(date, widget.selectedDate),
    );
    return index < 0 ? 0 : index;
  }

  ScrollController? _carouselPrimaryController() {
    if (_carouselController.hasClients &&
        _carouselController.position.haveDimensions) {
      return _carouselController;
    }
    return null;
  }

  bool _isCarouselScrollReady() =>
      _carousel && _columnWidth > 0 && _carouselPrimaryController() != null;

  bool _isTodayVisibleInWeek(List<DateTime> displayDates) {
    final todayKey = calendarDayKey(DateTime.now());
    final todayIndex = displayDates.indexWhere(
      (date) => isSameCalendarDay(date, todayKey),
    );
    if (todayIndex < 0) return false;
    if (!_carousel) return true;

    final scrollController = _carouselPrimaryController();
    if (scrollController == null || _columnWidth <= 0) return false;
    return _camera.isDateVisible(
      date: todayKey,
      offset: scrollController.offset,
      viewportWidth: scrollController.position.viewportDimension,
    );
  }

  DateTime _weekViewportStart(List<DateTime> displayDates) {
    if (displayDates.isEmpty) {
      return calendarDayKey(widget.selectedDate);
    }
    if (!_carousel || _columnWidth <= 0) {
      return calendarDayKey(displayDates.first);
    }
    final primary = _carouselPrimaryController();
    if (primary == null) {
      return calendarDayKey(widget.selectedDate);
    }
    final start = weekCarouselViewportStartIndex(
      offset: primary.offset,
      columnWidth: _columnWidth,
      dayCount: displayDates.length,
      visibleDays: _visibleDays,
    );
    final index = start.clamp(0, displayDates.length - 1);
    return calendarDayKey(displayDates[index]);
  }

  void _updateTodayChipVisibility(List<DateTime> displayDates) {
    if (!mounted) return;
    _showTodayChip = !_isTodayVisibleInWeek(displayDates);
    publishCalendarToolbarViewState(
      ref,
      CalendarToolbarViewState(
        showToday: _showTodayChip,
        weekViewportStart: _weekViewportStart(displayDates),
        weekVisibleDays: _visibleDays,
      ),
    );
  }

  void _updateTodayChipFromScroll() {
    if (!mounted) return;
    _updateTodayChipVisibility(_displayDatesForSelected());
  }

  /// Cancel any pending post-frame / animateTo, then run when the camera is ready.
  void _runCameraPipeline({required bool animate, int settleFrames = 0}) {
    final job = ++_cameraJob;
    void attempt([int tries = 0]) {
      if (!mounted || job != _cameraJob) return;
      if (tries < settleFrames) {
        WidgetsBinding.instance.addPostFrameCallback((_) => attempt(tries + 1));
        return;
      }
      if (!_carousel) {
        _session.consumeReveal();
        _updateTodayChipFromScroll();
        return;
      }
      if (!_isCarouselScrollReady()) {
        if (tries < settleFrames + 32) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => attempt(tries + 1),
          );
        }
        return;
      }
      _applyCameraPipeline(animate: animate);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => attempt());
  }

  void _applyCameraPipeline({required bool animate}) {
    final resizing = _carouselViewportKey.currentState?.resizeActive == true;
    if (resizing) return;

    final pendingLeft = _session.pendingLeftIndex;
    if (pendingLeft != null) {
      _session.consumePendingLeftIndex();
      _session.consumeReveal();
      if (animate) {
        _scrollCarouselToOffset(
          _camera.offsetForLeftIndex(pendingLeft),
          animate: true,
          onComplete: () {
            _dropSlotIfOffCamera();
            _updateTodayChipFromScroll();
          },
        );
      } else {
        _jumpCameraToLeftIndex(pendingLeft);
        _dropSlotIfOffCamera();
        _updateTodayChipFromScroll();
      }
      return;
    }

    if (_session.canApplyReveal) {
      final date = _session.revealDate();
      _session.consumeReveal();
      if (date != null) {
        _centerOnDayIndex(_session.dayIndexOf(date), animate: animate);
        _dropSlotIfOffCamera();
        return;
      }
    } else {
      _session.consumeReveal();
    }

    _dropSlotIfOffCamera();
    _updateTodayChipFromScroll();
  }

  int _currentCameraLeftIndex() {
    if (!_carousel || _columnWidth <= 0) return 0;
    final primary = _carouselPrimaryController();
    if (primary == null) return _selectedDateIndex();
    return _camera.leftIndexForOffset(primary.offset);
  }

  void _jumpCameraToLeftIndex(int leftIndex) {
    if (!_carousel || _columnWidth <= 0) return;
    final primary = _carouselPrimaryController();
    if (primary == null ||
        !primary.hasClients ||
        !primary.position.haveDimensions) {
      return;
    }
    final target = _camera
        .offsetForLeftIndex(leftIndex)
        .clamp(
          primary.position.minScrollExtent,
          primary.position.maxScrollExtent,
        )
        .toDouble();
    if ((primary.offset - target).abs() < 0.5) return;
    primary.jumpTo(target);
  }

  void _centerOnDayIndex(int dayIndex, {required bool animate}) {
    if (!_carousel || _columnWidth <= 0) return;

    final primary = _carouselPrimaryController();
    if (primary == null ||
        !primary.hasClients ||
        !primary.position.haveDimensions) {
      return;
    }

    final pos = primary.position;
    final target = _camera.snapOffset(
      offset: _camera.offsetToRevealDayIndex(dayIndex),
      minExtent: pos.minScrollExtent,
      maxExtent: pos.maxScrollExtent,
    );

    _scrollCarouselToOffset(
      target,
      animate: animate,
      onComplete: _updateTodayChipFromScroll,
    );
  }

  void _interruptCarouselProgrammaticScroll() {
    _cameraJob++;
    _cameraBusy = false;
  }

  void _scrollCarouselToOffset(
    double target, {
    required bool animate,
    void Function()? onComplete,
  }) {
    final controller = _carouselPrimaryController();
    if (controller == null ||
        !controller.hasClients ||
        !controller.position.haveDimensions) {
      return;
    }

    final clamped = target.clamp(
      controller.position.minScrollExtent,
      controller.position.maxScrollExtent,
    );

    final job = ++_cameraJob;

    void finish() {
      if (!mounted || job != _cameraJob) return;
      _cameraBusy = false;
      _rebuild(() {});
      onComplete?.call();
    }

    final distance = (controller.offset - clamped).abs();
    if (distance < 1) {
      if (_cameraBusy) {
        controller.jumpTo(clamped);
      }
      _cameraBusy = false;
      finish();
      return;
    }

    _cameraBusy = true;
    if (!animate) {
      controller.jumpTo(clamped);
      finish();
      return;
    }

    unawaited(
      controller
          .animateTo(
            clamped,
            duration: weekCarouselAttractDuration(
              distance: distance,
              columnWidth: _columnWidth,
            ),
            curve: AlmanacCurves.snap,
          )
          .whenComplete(finish),
    );
  }

  bool _isSelectedDateLeftAligned() {
    if (!_carousel || _columnWidth <= 0) return false;
    final primary = _carouselPrimaryController();
    if (primary == null ||
        !primary.hasClients ||
        !primary.position.haveDimensions) {
      return false;
    }
    final target = _camera
        .offsetToRevealDayIndex(_selectedDateIndex())
        .clamp(
          primary.position.minScrollExtent,
          primary.position.maxScrollExtent,
        );
    return (primary.offset - target).abs() < 1.5;
  }

  WeekDropTarget? _resolveMoveTarget(Offset globalPosition) {
    if (_carousel) {
      return _carouselViewportKey.currentState?.dropTargetAt(globalPosition);
    }
    return _wideGridKey.currentState?.dropTargetAt(globalPosition);
  }

  void _snapCarouselToNearestColumn({bool animate = true}) {
    if (!_carousel || _columnWidth <= 0) return;

    final primary = _carouselPrimaryController();
    if (primary == null || !primary.position.haveDimensions) return;

    final pos = primary.position;
    final target = _camera.snapOffset(
      offset: pos.pixels,
      minExtent: pos.minScrollExtent,
      maxExtent: pos.maxScrollExtent,
    );
    if ((pos.pixels - target).abs() < 0.5) {
      _updateTodayChipFromScroll();
      _rebuild(() {});
      return;
    }

    _scrollCarouselToOffset(
      target,
      animate: animate,
      onComplete: _updateTodayChipFromScroll,
    );
  }

  bool _isDateVisibleInViewport(DateTime date) {
    if (!_carousel) {
      return _wideWeekDates().any((day) => isSameCalendarDay(day, date));
    }
    if (_columnWidth <= 0) return false;
    final primary = _carouselPrimaryController();
    if (primary == null ||
        !primary.hasClients ||
        !primary.position.haveDimensions) {
      return false;
    }
    return _camera.isDateVisible(
      date: date,
      offset: primary.offset,
      viewportWidth: primary.position.viewportDimension,
    );
  }

  void _shiftCarouselWindowIfNeeded() {
    if (!_carousel) return;
    if (_isDateVisibleInViewport(widget.selectedDate)) return;
    final shift = _camera.shiftToContain(widget.selectedDate);
    if (shift == null) return;

    _session.applyWindow(shift.camera);

    final primary = _carouselPrimaryController();
    if (primary != null &&
        primary.hasClients &&
        primary.position.haveDimensions &&
        _columnWidth > 0) {
      primary.position.correctBy(shift.correctBy);
    }
  }

  void _shiftWideWeek(bool next) {
    if (!mounted) return;
    final date = calendarDayKey(
      widget.selectedDate.add(Duration(days: next ? 7 : -7)),
    );
    final callback =
        widget.onSelectedDateInWeekChanged ?? widget.onDateSelected;
    callback(date);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _wideGridKey.currentState?.resumeMoveAutoscroll();
    });
  }

  void _extendCarouselWindow(bool next) {
    if (!_carousel || !mounted) return;
    final extended = _camera.extend(next: next);
    _rebuild(() {
      _session.applyWindow(extended.camera);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (extended.prependDays > 0) {
        final primary = _carouselPrimaryController();
        if (primary != null &&
            primary.hasClients &&
            primary.position.haveDimensions &&
            _columnWidth > 0) {
          primary.position.correctBy(extended.correctBy);
        }
      }
      _carouselViewportKey.currentState?.resumeMoveAutoscroll();
    });
  }

  void _onCarouselUserPanStart() {
    _session.onUserSwipeStart();
    _dayHighlight.value = _session.highlight;
    _disarmWeekEvent();
  }

  void _dropSlotIfOffCamera() {
    final primary = _carouselPrimaryController();
    if (primary == null || !primary.position.haveDimensions) return;
    _session.onSlotChanged(_effectiveSlot);
    final next = _session.slotAfterCamera(
      offset: primary.offset,
      viewportWidth: primary.position.viewportDimension,
    );
    if (next == null && _effectiveSlot != null) {
      _setSlot(null);
    }
  }

  bool _handleCarouselScrollNotification(ScrollNotification notification) {
    if (!_carousel || _weekDragActive) return false;
    if (notification.metrics.axis != Axis.horizontal) return false;

    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      if (_carouselViewportKey.currentState?.resizeActive == true) {
        return false;
      }
      if (_cameraBusy) {
        _interruptCarouselProgrammaticScroll();
      }
      _onCarouselUserPanStart();
      return false;
    }

    if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      _dropSlotIfOffCamera();
      if (!_cameraBusy) {
        _updateTodayChipFromScroll();
      }
    }

    return false;
  }
}
