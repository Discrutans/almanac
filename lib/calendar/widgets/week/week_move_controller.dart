import 'package:flutter/material.dart';

import '../../calendar_event_index.dart';
import '../../calendar_types.dart';
import '../../event_time_interval.dart';
import '../../event_time_utils.dart';
import 'week_drag_policy.dart';
import 'week_drop_hit_test.dart';
import 'week_grid_slot.dart';
import 'week_move_types.dart';

/// Single owner of week-grid move preview + commit (carousel and wide).
class WeekMoveController extends ChangeNotifier {
  WeekMoveController({required this.resolveTarget});

  /// Layout-specific hit-test (carousel timed box vs wide timed viewport).
  WeekDropTarget? Function(Offset global) resolveTarget;

  bool active = false;
  Offset? lastGlobal;
  WeekMovePayload? payload;
  WeekDropPreview? preview;
  DateTime? highlightDate;

  WeekMoveCandidate? _pendingCandidate;
  int? _pendingPointer;
  Offset? _pendingGlobal;
  int _grabOffsetMinutes = 0;
  int _grabDurationMinutes = kWeekTimeSnapMinutes;

  int? get pendingPointer => _pendingPointer;

  Duration? get pendingDelay => _pendingCandidate?.delay;

  Offset? get pendingGlobal => _pendingGlobal;

  AppEvent? get draggingEvent {
    final p = payload;
    return p is WeekMoveEventPayload ? p.event : null;
  }

  WeekGridSlot? get draggingSlot {
    final p = payload;
    return p is WeekMoveSlotPayload ? p.slot : null;
  }

  bool get hasPendingCandidate => _pendingCandidate != null;

  /// Register a move candidate for [pointer] (tile / armed / slot body).
  void offer({
    required int pointer,
    required Offset global,
    required WeekMoveCandidate candidate,
  }) {
    if (active) return;
    _pendingPointer = pointer;
    _pendingGlobal = global;
    _pendingCandidate = candidate;
  }

  /// Consumed by the timed-layer hold recognizer when the hold wins.
  WeekMoveCandidate? takeCandidate(int pointer) {
    if (_pendingPointer != pointer) return null;
    final candidate = _pendingCandidate;
    _pendingCandidate = null;
    _pendingPointer = null;
    _pendingGlobal = null;
    return candidate;
  }

  void clearOffer(int pointer) {
    if (_pendingPointer != pointer) return;
    _pendingCandidate = null;
    _pendingPointer = null;
    _pendingGlobal = null;
  }

  void start(WeekMoveCandidate candidate, {required Offset global}) {
    candidate.onBeforeStart?.call();
    active = true;
    payload = candidate.payload;
    lastGlobal = null;
    preview = null;
    highlightDate = null;
    _grabDurationMinutes = _durationForPayload(candidate.payload);
    _grabOffsetMinutes = _computeGrabOffset(global, candidate.payload);
    notifyListeners();
    pointerMove(global);
  }

  int _durationForPayload(WeekMovePayload payload) {
    return switch (payload) {
      WeekMoveEventPayload(
        :final event,
        :final sourceStartMinutes,
        :final sourceEndMinutes,
        :final intervalIndex,
      )
          when event.isTimed =>
        () {
          final start =
              sourceStartMinutes ?? _windowStartMinutes(event, intervalIndex);
          final end =
              sourceEndMinutes ??
              _windowEndMinutes(event, intervalIndex, start);
          return (end - start).clamp(kWeekTimeSnapMinutes, 24 * 60);
        }(),
      WeekMoveSlotPayload(:final slot) =>
        (slot.endMinutes - slot.startMinutes).clamp(
          kWeekTimeSnapMinutes,
          24 * 60,
        ),
      _ => kWeekTimeSnapMinutes,
    };
  }

  int _windowStartMinutes(AppEvent event, int intervalIndex) {
    final windows = event.timeWindows;
    if (intervalIndex >= 0 && intervalIndex < windows.length) {
      return intervalStartMinutes(windows[intervalIndex]) ??
          eventStartMinutesOfDay(event);
    }
    return eventStartMinutesOfDay(event);
  }

  int _windowEndMinutes(AppEvent event, int intervalIndex, int start) {
    final windows = event.timeWindows;
    if (intervalIndex >= 0 && intervalIndex < windows.length) {
      return intervalEndMinutes(windows[intervalIndex], startMinutes: start) ??
          eventDisplayEndMinutesOfDay(event);
    }
    return eventDisplayEndMinutesOfDay(event);
  }

  int _computeGrabOffset(Offset global, WeekMovePayload payload) {
    final target = resolveTarget(global);
    final rawMinutes = target?.minutesOfDay;
    if (rawMinutes == null || target!.isAllDayHost) return 0;

    return switch (payload) {
      WeekMoveEventPayload(
        :final event,
        :final intervalIndex,
        :final sourceStartMinutes,
        :final sourceEndMinutes,
      )
          when event.isTimed =>
        () {
          final start =
              sourceStartMinutes ?? _windowStartMinutes(event, intervalIndex);
          final end =
              sourceEndMinutes ??
              _windowEndMinutes(event, intervalIndex, start);
          final duration = (end - start).clamp(kWeekTimeSnapMinutes, 24 * 60);
          final snapped = snapWeekMinutes(rawMinutes);
          return (snapped - start).clamp(0, duration - kWeekTimeSnapMinutes);
        }(),
      WeekMoveSlotPayload(:final slot) => () {
        final duration = (slot.endMinutes - slot.startMinutes).clamp(
          kWeekTimeSnapMinutes,
          24 * 60,
        );
        final snapped = snapWeekMinutes(rawMinutes);
        return (snapped - slot.startMinutes).clamp(
          0,
          duration - kWeekTimeSnapMinutes,
        );
      }(),
      _ => 0,
    };
  }

  WeekDropTarget? _targetWithGrab(WeekDropTarget? target) {
    if (target == null || target.minutesOfDay == null || target.isAllDayHost) {
      return target;
    }
    final raw = target.minutesOfDay!;
    final start = snapWeekMinutes(
      raw - _grabOffsetMinutes,
    ).clamp(0, 24 * 60 - kWeekTimeSnapMinutes);
    return target.copyWith(minutesOfDay: start);
  }

  void pointerMove(Offset global) {
    if (!active) return;
    lastGlobal = global;
    _refreshFromPointer(global);
  }

  void update(Offset global) => pointerMove(global);

  void refreshAfterLayout() {
    final global = lastGlobal;
    if (!active || global == null) return;
    _refreshFromPointer(global);
  }

  WeekMoveResult commit() {
    if (!active) return const WeekMoveCancelled();
    final global = lastGlobal;
    final movePayload = payload;
    if (global == null || movePayload == null) {
      return const WeekMoveRejected();
    }

    final target = _targetWithGrab(resolveTarget(global));
    if (target == null) {
      return const WeekMoveRejected();
    }

    return switch (movePayload) {
      WeekMoveEventPayload payload => _commitEvent(payload, target),
      WeekMoveSlotPayload(:final slot) => _commitSlot(slot, target),
    };
  }

  WeekMoveResult _commitEvent(
    WeekMoveEventPayload payload,
    WeekDropTarget target,
  ) {
    final event = payload.event;
    final intervalIndex = payload.intervalIndex;
    if (!weekEventMayDrop(event)) {
      return const WeekMoveRejected();
    }
    if (target.isAllDayHost || target.minutesOfDay == null) {
      final resolved = weekResolveDropCommit(event: event, target: target);
      if (!resolved.accepted) {
        return const WeekMoveRejected();
      }
      return WeekMoveEventMoved(
        event: event,
        date: resolved.date,
        startTime: resolved.startTime,
        intervalIndex: intervalIndex,
      );
    }

    final sourceDate = payload.sourceDate ?? calendarDayKey(event.start);
    final sourceStart =
        payload.sourceStartMinutes ?? _windowStartMinutes(event, intervalIndex);
    final dropMinutes = target.minutesOfDay!;
    final dayDelta = calendarDayKey(
      target.date,
    ).difference(calendarDayKey(sourceDate)).inDays;
    final clockDelta = dropMinutes - sourceStart;

    if (intervalIndex > 0 && dayDelta == 0) {
      if (dropMinutes == sourceStart) return const WeekMoveUnchanged();
      return WeekMoveEventMoved(
        event: event,
        date: calendarDayKey(event.start),
        startTime: timeOfDayFromMinutes(dropMinutes),
        intervalIndex: intervalIndex,
      );
    }

    final newStartDay = calendarDayKey(
      event.start,
    ).add(Duration(days: dayDelta));
    final newStartMinutes = (eventStartMinutesOfDay(event) + clockDelta).clamp(
      0,
      24 * 60 - kWeekTimeSnapMinutes,
    );
    if (isSameCalendarDay(newStartDay, event.start) &&
        newStartMinutes == eventStartMinutesOfDay(event)) {
      return const WeekMoveUnchanged();
    }
    return WeekMoveEventMoved(
      event: event,
      date: newStartDay,
      startTime: timeOfDayFromMinutes(newStartMinutes),
      intervalIndex: 0,
    );
  }

  WeekMoveResult _commitSlot(WeekGridSlot slot, WeekDropTarget target) {
    if (target.isAllDayHost || target.minutesOfDay == null) {
      return const WeekMoveRejected();
    }
    final moved = slot.movedTo(
      date: target.date,
      startMinutes: target.minutesOfDay!,
    );
    if (moved.date == slot.date &&
        moved.startMinutes == slot.startMinutes &&
        moved.endMinutes == slot.endMinutes) {
      return const WeekMoveUnchanged();
    }
    final resolved = weekResolveSlotDrop(slot: slot, target: target);
    if (!resolved.accepted || resolved.slot == null) {
      return const WeekMoveRejected();
    }
    return WeekMoveSlotMoved(resolved.slot!);
  }

  void finish() {
    if (!active &&
        payload == null &&
        preview == null &&
        _pendingCandidate == null) {
      return;
    }
    active = false;
    lastGlobal = null;
    payload = null;
    preview = null;
    highlightDate = null;
    _grabOffsetMinutes = 0;
    _grabDurationMinutes = kWeekTimeSnapMinutes;
    _pendingCandidate = null;
    _pendingPointer = null;
    _pendingGlobal = null;
    notifyListeners();
  }

  void cancel() {
    finish();
  }

  void _refreshFromPointer(Offset global) {
    final target = _targetWithGrab(resolveTarget(global));
    final nextPreview = weekDropPreviewForTarget(
      target: target,
      dragging: draggingEvent,
      draggingSlot: draggingSlot,
      durationMinutes: _grabDurationMinutes,
    );
    _setVisual(preview: nextPreview, highlight: target?.date);
  }

  void _setVisual({
    required WeekDropPreview? preview,
    required DateTime? highlight,
  }) {
    final samePreview =
        preview == this.preview ||
        (preview != null &&
            this.preview != null &&
            preview.isOnDate(this.preview!.date) &&
            preview.startMinutes == this.preview!.startMinutes &&
            preview.endMinutes == this.preview!.endMinutes);
    final sameHighlight =
        highlight == null && highlightDate == null ||
        (highlight != null &&
            highlightDate != null &&
            isSameCalendarDay(highlight, highlightDate!));
    if (samePreview && sameHighlight) return;
    this.preview = preview;
    highlightDate = highlight;
    notifyListeners();
  }
}
