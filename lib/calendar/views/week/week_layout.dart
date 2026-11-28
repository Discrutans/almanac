part of '../week_view.dart';

extension _WeekLayout on _WeekCalendarViewState {
  Widget _buildWeekLayout(BuildContext context) {
    final eventsIndex = _eventsIndexCache.of(widget.events);

    final layout = WeekEventActionsScope(
      onOpen: widget.onEditEvent,
      onDelete: widget.onDeleteEvent,
      onDuplicate: widget.onDuplicateEvent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = DateCellLayout.isCompact(constraints.maxWidth);
          final carousel = DateCellLayout.useWeekCarousel(constraints.maxWidth);
          final carouselInnerWidth = constraints.maxWidth;
          final columnWidth = carousel
              ? DateCellLayout.weekCarouselColumnWidth(
                  carouselInnerWidth,
                  visibleDays: _visibleDays,
                  hourGutter: kWeekCarouselHourLabelWidth,
                )
              : null;

          final previousWidth = _lastLayoutColumnWidth;
          _carousel = carousel;
          _columnWidth = columnWidth ?? 0;
          _session.onLayout(
            columnWidth: _columnWidth,
            visibleDays: _visibleDays,
          );
          if (_carousel && _columnWidth > 0 && _columnWidth != previousWidth) {
            _lastLayoutColumnWidth = _columnWidth;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              final resizing =
                  _carouselViewportKey.currentState?.resizeActive == true;
              if (resizing) return;
              final pendingLeft = _session.pendingLeftIndex;
              if (pendingLeft != null) {
                _session.consumePendingLeftIndex();
                _session.consumeReveal();
                _jumpCameraToLeftIndex(pendingLeft);
                _dropSlotIfOffCamera();
                _updateTodayChipFromScroll();
                return;
              }
              if (previousWidth > 0 &&
                  _session.reveal == WeekRevealTarget.none &&
                  _isCarouselScrollReady()) {
                final remapped =
                    WeekCamera(
                      windowStart: _session.windowStart,
                      weeksBehind: _session.weeksBehind,
                      weeksAhead: _session.weeksAhead,
                      columnWidth: previousWidth,
                      visibleDays: _visibleDays,
                    ).remappedOffset(
                      currentOffset: _carouselController.hasClients
                          ? _carouselController.offset
                          : 0,
                      newColumnWidth: _columnWidth,
                      newVisibleDays: _visibleDays,
                    );
                _scrollCarouselToOffset(remapped, animate: false);
                _dropSlotIfOffCamera();
                _updateTodayChipFromScroll();
                return;
              }
              if (_session.canApplyReveal && !_cameraBusy && !_weekDragActive) {
                _runCameraPipeline(animate: false);
                return;
              }
              _updateTodayChipFromScroll();
            });
          }

          if (carousel) {
            return _WeekCarouselPanel(
              height: constraints.maxHeight,
              columnWidth: _columnWidth,
              viewportWidth: carouselInnerWidth,
              laneDates: _displayDatesForSelected(),
              selectedDate: widget.selectedDate,
              eventsIndex: eventsIndex,
              activeProfileId: widget.activeProfileId,
              colorFilter: widget.colorFilter,
              profileSeedColors: widget.profileSeedColors,
              profileNamesById: widget.profileNamesById,
              onDateSelected: (date) {
                _selectFromGrid = true;
                _dayHighlight.value = true;
                widget.onDateSelected(date);
              },
              onDateLongPress: widget.onDateLongPress,
              highlightSelectedDay: _dayHighlight,
              onEditEvent: widget.onEditEvent,
              onEventUpdated: widget.onEventUpdated,
              onShiftQuickAction: widget.onShiftQuickAction,
              onEventMoved: widget.onEventMoved,
              onEventResized: widget.onEventResized,
              scrollController: _carouselController,
              viewportKey: _carouselViewportKey,
              move: _move,
              onMoveResult: _onMoveResult,
              onScrollNotification: _handleCarouselScrollNotification,
              scrollLocked: _weekDragActive,
              visibleDays: _visibleDays,
              onExtendWindow: _extendCarouselWindow,
              hideEmptyWeekHours: widget.hideEmptyWeekHours,
              weekHourPaddingBefore: widget.weekHourPaddingBefore,
              weekHourPaddingAfter: widget.weekHourPaddingAfter,
              weekHourZoomLevel: widget.weekHourZoomLevel,
              onWeekHourZoomLevelChanged: widget.onWeekHourZoomLevelChanged,
              forceFullHourAxis: _weekDragActive,
              dragSession: _weekDragSession,
              onEmptySlotTap: widget.onEmptySlotTap,
              selectedSlot: _effectiveSlot,
              onSelectedSlotChanged: _setSlot,
              onUserHorizontalDragStart: _onCarouselUserPanStart,
              onUserHorizontalDragEnd: _dropSlotIfOffCamera,
            );
          }

          final weekDates = _wideWeekDates();
          final strip = CalendarWeekStrip(
            weekDates: weekDates,
            selectedDate: widget.selectedDate,
            eventsIndex: eventsIndex,
            onDateSelected: (date) {
              _selectFromGrid = true;
              widget.onDateSelected(date);
            },
            onDateLongPress: widget.onDateLongPress,
            activeProfileId: widget.activeProfileId,
            colorFilter: widget.colorFilter,
            viewportWidth: carouselInnerWidth,
            compact: isCompact,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CalendarGridPanel(
                showWeekdayHeader: false,
                child: Row(
                  children: [
                    const SizedBox(width: kWeekHourLabelWidth),
                    Expanded(child: strip),
                  ],
                ),
              ),
              const SizedBox(height: AlmanacSpacing.sm),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, eventConstraints) {
                    return _WeekEventsPanel(
                      height: eventConstraints.maxHeight,
                      weekDates: weekDates,
                      eventsIndex: eventsIndex,
                      selectedDate: widget.selectedDate,
                      activeProfileId: widget.activeProfileId,
                      colorFilter: widget.colorFilter,
                      profileSeedColors: widget.profileSeedColors,
                      profileNamesById: widget.profileNamesById,
                      onEditEvent: widget.onEditEvent,
                      onEventUpdated: widget.onEventUpdated,
                      onShiftQuickAction: widget.onShiftQuickAction,
                      onEventMoved: widget.onEventMoved,
                      onEventResized: widget.onEventResized,
                      onRefresh: widget.onRefresh,
                      hideEmptyWeekHours: widget.hideEmptyWeekHours,
                      weekHourPaddingBefore: widget.weekHourPaddingBefore,
                      weekHourPaddingAfter: widget.weekHourPaddingAfter,
                      weekHourZoomLevel: widget.weekHourZoomLevel,
                      onWeekHourZoomLevelChanged:
                          widget.onWeekHourZoomLevelChanged,
                      dragSession: _weekDragSession,
                      onEmptySlotTap: widget.onEmptySlotTap,
                      selectedSlot: _effectiveSlot,
                      onSelectedSlotChanged: _setSlot,
                      gridKey: _wideGridKey,
                      move: _move,
                      onMoveResult: _onMoveResult,
                      forceFullHourAxis: _weekDragActive,
                      onShiftWeek: _shiftWideWeek,
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
    final armedId = _armedEventId;
    if (armedId == null) return layout;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.delete): () {
          final event = widget.events.where((item) => item.id == armedId);
          if (event.isEmpty) return;
          widget.onDeleteEvent(event.first);
        },
        const SingleActivator(LogicalKeyboardKey.backspace): () {
          final event = widget.events.where((item) => item.id == armedId);
          if (event.isEmpty) return;
          widget.onDeleteEvent(event.first);
        },
      },
      child: Focus(autofocus: true, child: layout),
    );
  }
}
