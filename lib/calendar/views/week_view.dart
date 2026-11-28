import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/calendar_toolbar_providers.dart';
import '../../core/theme/almanac_tokens.dart';
import '../../core/ui/almanac_card.dart';
import '../calendar_event_index.dart';
import '../calendar_types.dart';
import '../widgets/chrome/calendar_grid_panel.dart';
import '../widgets/chrome/calendar_week_strip.dart';
import '../widgets/chrome/date_cell.dart';
import '../widgets/event_list_item.dart';
import '../widgets/week/week_camera.dart';
import '../widgets/week/week_carousel_snap_physics.dart';
import '../widgets/week/week_carousel_unified.dart';
import '../widgets/week/week_session.dart';
import '../widgets/week/week_move_types.dart';
import '../widgets/schedule_quick_actions_bar.dart';
import '../widgets/week/week_day_column.dart';
import '../widgets/week/week_event_actions_scope.dart';
import '../widgets/week/week_events_drop_grid.dart';
import '../widgets/week/week_drag_policy.dart';
import '../widgets/week/week_drop_hit_test.dart';
import '../widgets/week/week_move_controller.dart';
import '../widgets/week/week_hour_axis.dart';
import '../widgets/week/week_grid_slot.dart';

part 'week/week_carousel_sync.dart';
part 'week/week_events_panel.dart';
part 'week/week_carousel_panel.dart';
part 'week/week_layout.dart';

/// Недельный вид: полоска дат сверху, колонки событий снизу.
///
/// На узких экранах включается «карусель»: даты и события дня в одной колонке,
/// прокручиваются единым горизонтальным скроллом.
class WeekCalendarView extends ConsumerStatefulWidget {
  const WeekCalendarView({
    super.key,
    required this.focusedMonth,
    required this.selectedDate,
    required this.events,
    required this.onDateSelected,
    this.onSelectedDateInWeekChanged,
    this.onDateLongPress,
    required this.onEditEvent,
    required this.onDeleteEvent,
    this.onDuplicateEvent,
    this.onEventUpdated,
    this.onShiftQuickAction,
    required this.activeProfileId,
    this.colorFilter = const {},
    this.profileSeedColors = const {},
    this.profileNamesById = const {},
    this.onEventMoved,
    this.onEventResized,
    this.onRefresh,
    this.scrollToTodayNonce = 0,
    this.hideEmptyWeekHours = false,
    this.weekVisibleDays = 7,
    this.weekHourPaddingBefore = 2,
    this.weekHourPaddingAfter = 1,
    this.weekHourZoomLevel = kWeekHourZoomLevelDefault,
    this.onWeekHourZoomLevelChanged,
    this.lockedByOtherEventIds = const {},
    this.onEmptySlotTap,
    this.selectedSlot,
    this.onSelectedSlotChanged,
    this.navDirection = 0,
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<AppEvent> events;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<DateTime>? onSelectedDateInWeekChanged;
  final ValueChanged<DateTime>? onDateLongPress;
  final ValueChanged<AppEvent> onEditEvent;
  final EventDeleteCallback onDeleteEvent;
  final ValueChanged<AppEvent>? onDuplicateEvent;
  final ValueChanged<AppEvent>? onEventUpdated;
  final ShiftQuickActionCallback? onShiftQuickAction;
  final String activeProfileId;
  final Set<int> colorFilter;
  final Map<String, Color> profileSeedColors;
  final Map<String, String> profileNamesById;
  final WeekEventMoveCallback? onEventMoved;
  final WeekEventResizeCallback? onEventResized;
  final Future<void> Function()? onRefresh;
  final int scrollToTodayNonce;
  final bool hideEmptyWeekHours;
  final int weekVisibleDays;
  final int weekHourPaddingBefore;
  final int weekHourPaddingAfter;
  final int weekHourZoomLevel;
  final ValueChanged<int>? onWeekHourZoomLevelChanged;
  final Set<String> lockedByOtherEventIds;
  final void Function(DateTime date, TimeOfDay time)? onEmptySlotTap;
  final WeekGridSlot? selectedSlot;
  final ValueChanged<WeekGridSlot?>? onSelectedSlotChanged;
  final int navDirection;

  @override
  ConsumerState<WeekCalendarView> createState() => _WeekCalendarViewState();

  static List<DateTime> weekDays(DateTime date) {
    final start = calendarWeekStartMonday(date);
    return List.generate(7, (index) {
      final day = start.add(Duration(days: index));
      return calendarDayKey(day);
    });
  }

  static List<DateTime> visibleSpanDates(DateTime date, int visibleDays) {
    return weekVisibleSpanDates(date, visibleDays);
  }
}

class _WeekCalendarViewState extends ConsumerState<WeekCalendarView> {
  /// Горизонтальный padding карточек карусели — учитывается при расчёте ширины колонки.
  static const _carouselCardPadding = EdgeInsets.symmetric(
    vertical: AlmanacSpacing.xs,
  );

  final _carouselController = ScrollController();

  final _carouselViewportKey = GlobalKey<WeekCarouselUnifiedState>();

  final _eventsIndexCache = EventDayIndexCache();

  /// One in-flight camera command. Bumped to cancel stale post-frames / animateTo.
  int _cameraJob = 0;
  bool _cameraBusy = false;
  bool _carousel = false;
  double _columnWidth = 0;
  bool _showTodayChip = false;
  var _lastLayoutColumnWidth = 0.0;
  late final WeekMoveController _move;
  var _moveWasActive = false;
  final _wideGridKey = GlobalKey<WeekEventsDropGridState>();
  String? _armedEventId;
  final _dayHighlight = ValueNotifier(true);
  late final WeekSession _session;
  WeekGridSlot? _localSlot;
  var _selectFromGrid = false;
  late DateTime _wideSpanStart;

  int get _visibleDays => widget.weekVisibleDays == 3 ? 3 : 7;

  WeekCamera get _camera => _session.camera;

  bool get _weekDragActive => _move.active;

  WeekGridSlot? get _effectiveSlot =>
      widget.onSelectedSlotChanged != null ? widget.selectedSlot : _localSlot;

  @override
  void initState() {
    super.initState();
    _move = WeekMoveController(resolveTarget: _resolveMoveTarget);
    _moveWasActive = _move.active;
    _move.addListener(_onMoveActiveChanged);
    _session = WeekSession(
      selectedDate: widget.selectedDate,
      visibleDays: _visibleDays,
    );
    _session.onSlotChanged(_effectiveSlot);
    _wideSpanStart = calendarDayKey(widget.selectedDate);
    // Проверено 2026-11-04: после оверлея камера возвращает левый день, а не
    // выравнивает слот/выбранную дату.
    final savedStart = ref
        .read(calendarToolbarViewStateProvider)
        ?.weekViewportStart;
    if (savedStart != null &&
        _session.dates.any((day) => isSameCalendarDay(day, savedStart))) {
      _session.pendingLeftIndex = _session.dayIndexOf(savedStart);
      _session.reveal = WeekRevealTarget.none;
    }
    _runCameraPipeline(animate: false, settleFrames: 2);
  }

  void _rebuild(VoidCallback fn) => setState(fn);

  WeekDragSession get _weekDragSession => WeekDragSession(
    armedEventId: _armedEventId,
    lockedByOtherIds: widget.lockedByOtherEventIds,
    onArmed: (event) {
      if (!mounted) return;
      _session.onSlotChanged(null);
      _rebuild(() {
        _armedEventId = event.id;
        _localSlot = null;
      });
      widget.onSelectedSlotChanged?.call(null);
    },
    onBackgroundTap: _disarmWeekEvent,
  );

  void _onMoveActiveChanged() {
    final active = _move.active;
    if (active == _moveWasActive) return;
    _moveWasActive = active;
    _session.moving = active;
    if (!mounted) return;
    setState(() {});
  }

  void _onMoveResult(WeekMoveResult result) {
    switch (result) {
      case WeekMoveEventMoved(
        :final event,
        :final date,
        :final startTime,
        :final intervalIndex,
      ):
        unawaited(HapticFeedback.selectionClick());
        if (startTime != null) {
          final pinMinutes = startTime.hour * 60 + startTime.minute;
          _carouselViewportKey.currentState?.retargetViewportPin(pinMinutes);
          _wideGridKey.currentState?.retargetViewportPin(pinMinutes);
        }
        _armedEventId = null;
        widget.onEventMoved?.call(event, date, startTime, intervalIndex);
        if (!isSameCalendarDay(date, widget.selectedDate)) {
          widget.onSelectedDateInWeekChanged?.call(date);
        }
        if (_carousel) {
          _snapCarouselToNearestColumn();
        }
      case WeekMoveSlotMoved(:final slot):
        _carouselViewportKey.currentState?.retargetViewportPin(
          slot.startMinutes,
        );
        _wideGridKey.currentState?.retargetViewportPin(slot.startMinutes);
        _setSlot(slot);
      case WeekMoveRejected():
        unawaited(HapticFeedback.selectionClick());
      case WeekMoveUnchanged():
      case WeekMoveCancelled():
        break;
    }
    if (_move.active) {
      _move.finish();
    }
    if (mounted && _carousel && !_move.active) {
      setState(() {});
    }
  }

  void _setSlot(WeekGridSlot? slot) {
    _session.onSlotChanged(slot);
    if (slot != null && !isSameCalendarDay(slot.date, widget.selectedDate)) {
      _selectFromGrid = true;
      widget.onSelectedDateInWeekChanged?.call(slot.date);
    }
    if (widget.onSelectedSlotChanged != null) {
      if (_armedEventId != null) {
        _rebuild(() {
          _armedEventId = null;
        });
      }
      widget.onSelectedSlotChanged!(slot);
    } else {
      _rebuild(() {
        _localSlot = slot;
        if (slot != null) {
          _armedEventId = null;
        }
      });
    }
  }

  void _disarmWeekEvent() {
    if (_armedEventId == null) return;
    _rebuild(() {
      _armedEventId = null;
    });
  }

  bool _sameWeek(DateTime a, DateTime b) {
    return isSameCalendarDay(
      calendarWeekStartMonday(a),
      calendarWeekStartMonday(b),
    );
  }

  @override
  void didUpdateWidget(covariant WeekCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _session.moving = _weekDragActive;
    _session.onSlotChanged(_effectiveSlot);

    if (widget.scrollToTodayNonce != oldWidget.scrollToTodayNonce) {
      final selectedDateChanged = !isSameCalendarDay(
        oldWidget.selectedDate,
        widget.selectedDate,
      );
      _session.onTodayPressed();
      _dayHighlight.value = _session.highlight;
      _runCameraPipeline(
        animate: false,
        settleFrames: selectedDateChanged ? 2 : 0,
      );
      return;
    }

    final monthChanged =
        oldWidget.focusedMonth.year != widget.focusedMonth.year ||
        oldWidget.focusedMonth.month != widget.focusedMonth.month;
    final selectedDateChanged = !isSameCalendarDay(
      oldWidget.selectedDate,
      widget.selectedDate,
    );

    if (oldWidget.weekVisibleDays != widget.weekVisibleDays) {
      _session.onVisibleDaysChanging(leftIndex: _currentCameraLeftIndex());
      _session.visibleDays = _visibleDays;
      _wideSpanStart = calendarDayKey(widget.selectedDate);
    }

    if (selectedDateChanged) {
      if (!_weekDragActive &&
          !_selectFromGrid &&
          _effectiveSlot == null &&
          !_isDateVisibleInViewport(widget.selectedDate)) {
        _shiftCarouselWindowIfNeeded();
      }
      if (!_weekDragActive &&
          !_sameWeek(oldWidget.selectedDate, widget.selectedDate)) {
        _armedEventId = null;
        if (widget.onSelectedSlotChanged == null) {
          _localSlot = null;
          _session.onSlotChanged(null);
        }
      }
    }

    if (monthChanged && !selectedDateChanged) {
      _session.onMonthChangedWhileSameDate(
        selectedVisible: _isDateVisibleInViewport(widget.selectedDate),
      );
      _dayHighlight.value = _session.highlight;
      _runCameraPipeline(animate: false, settleFrames: 2);
      return;
    }

    if (selectedDateChanged) {
      final fromGrid = _selectFromGrid;
      _selectFromGrid = false;
      _syncWideSpan(fromGrid: fromGrid);
      final dayDelta = calendarDayKey(
        widget.selectedDate,
      ).difference(calendarDayKey(oldWidget.selectedDate)).inDays;
      final periodStep =
          _carousel &&
          !fromGrid &&
          !_weekDragActive &&
          dayDelta.abs() == 1 &&
          widget.navDirection == dayDelta;
      if (periodStep) {
        final nextLeft = (_currentCameraLeftIndex() + dayDelta).clamp(
          0,
          _camera.maxLeftIndex,
        );
        _session.onPeriodStep(date: widget.selectedDate, leftIndex: nextLeft);
        _dayHighlight.value = _session.highlight;
        _runCameraPipeline(
          animate: true,
          settleFrames: _isCarouselScrollReady() ? 0 : 1,
        );
      } else {
        _session.onSelectedDateChanged(
          date: widget.selectedDate,
          visible: fromGrid || _isDateVisibleInViewport(widget.selectedDate),
          leftAligned: _isSelectedDateLeftAligned(),
        );
        _dayHighlight.value = _session.highlight;
        if (_session.canApplyReveal && !fromGrid) {
          _runCameraPipeline(
            animate: true,
            settleFrames: _isCarouselScrollReady() ? 0 : 1,
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _move.removeListener(_onMoveActiveChanged);
    _dayHighlight.dispose();
    _carouselController.dispose();
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _buildWeekLayout(context);
}
