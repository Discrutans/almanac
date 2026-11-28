import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/almanac_tokens.dart';
import '../../calendar_types.dart';
import 'week_drag_policy.dart';
import 'week_event_cell_contour.dart';
import 'week_grid_slot.dart';
import 'week_hour_axis.dart';
import 'week_hour_grid.dart';
import 'week_ui_tokens.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
/// Рамка выделенного слота/события с круглыми ручками верх-лево и низ-право.
///
/// Тело: pointer down → [onBodyPointerDown] (hold распознаёт timed-слой).
class WeekSelectionFrame extends StatelessWidget {
  const WeekSelectionFrame({
    super.key,
    required this.axis,
    required this.startMinutes,
    required this.endMinutes,
    required this.color,
    this.showHandles = true,
    this.fillAlpha = WeekUiTokens.slotFillAlpha,
    this.borderWidth = WeekUiTokens.slotBorderWidth,
    this.liveMinutes,
    this.onStartHandleDrag,
    this.onEndHandleDrag,
    this.onHandleDragEnd,
    this.dragSlot,
    this.dragEvent,
    this.onBodyPointerDown,
    this.onBodyDragUpdate,
    this.onBodyDragEnd,
    this.dragging = false,
    this.onClear,
    this.showTimeLabel = false,
    this.absorbBodyTaps = false,
    this.onDurationMinutes,
  });

  static const frameKey = ValueKey('week-selection-frame');
  static const startHandleKey = ValueKey('week-resize-handle-start');
  static const endHandleKey = ValueKey('week-resize-handle-end');
  static const bodyDragKey = ValueKey('week-selection-body-drag');

  final WeekHourAxis axis;
  final int startMinutes;
  final int endMinutes;
  final Color color;
  final bool showHandles;
  final double fillAlpha;
  final double borderWidth;
  final int? liveMinutes;
  final GestureDragUpdateCallback? onStartHandleDrag;
  final GestureDragUpdateCallback? onEndHandleDrag;
  final VoidCallback? onHandleDragEnd;
  final WeekGridSlot? dragSlot;
  final AppEvent? dragEvent;
  final void Function(PointerDownEvent event)? onBodyPointerDown;
  final GestureDragUpdateCallback? onBodyDragUpdate;
  final VoidCallback? onBodyDragEnd;
  final bool dragging;
  final VoidCallback? onClear;
  final bool showTimeLabel;
  final bool absorbBodyTaps;
  final ValueChanged<int>? onDurationMinutes;

  @override
  Widget build(BuildContext context) {
    final rawTop = axis.yForMinutes(startMinutes);
    final rawBottom = axis.yForMinutes(endMinutes);
    final top = rawTop <= rawBottom ? rawTop : rawBottom;
    final bottom = rawTop <= rawBottom ? rawBottom : rawTop;
    final height = (bottom - top).clamp(
      kWeekHourMinEventHeight,
      axis.totalHeight > 0 ? axis.totalHeight : kWeekHourMinEventHeight * 8,
    );
    final canBodyDrag =
        onBodyPointerDown != null &&
        height < axis.totalHeight * 0.95 &&
        (dragSlot != null || dragEvent != null);
    final blockTaps = absorbBodyTaps && height < axis.totalHeight * 0.95;

    Widget? bodyHit;
    if (canBodyDrag || blockTaps) {
      Widget body = const ColoredBox(
        color: Color(0x01000000),
        child: SizedBox.expand(),
      );
      if (onBodyPointerDown != null) {
        body = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: onBodyPointerDown,
          child: body,
        );
      }
      if (onBodyDragUpdate != null) {
        body = RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: <Type, GestureRecognizerFactory>{
            PanGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                  () => PanGestureRecognizer(),
                  (instance) {
                    instance.onUpdate = onBodyDragUpdate;
                    instance.onEnd = onBodyDragEnd == null
                        ? null
                        : (_) => onBodyDragEnd!();
                    instance.onCancel = onBodyDragEnd;
                  },
                ),
          },
          child: body,
        );
      }
      bodyHit = Positioned(
        key: bodyDragKey,
        top: top,
        left: 0,
        right: 0,
        height: height,
        child: body,
      );
    }

    return Opacity(
      opacity: dragging ? WeekUiTokens.frameDraggingOpacity : 1,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            key: frameKey,
            top: 0,
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: CustomPaint(
                painter: WeekEventCellContourPainter(
                  axis: axis,
                  startMinutes: startMinutes,
                  endMinutes: endMinutes,
                  color: color.withValues(alpha: fillAlpha),
                  originY: 0,
                  borderColor: color,
                  borderWidth: borderWidth,
                ),
              ),
            ),
          ),
          if (bodyHit != null) bodyHit,
          if (onClear != null)
            Positioned(
              top: top + 2,
              right: 2,
              child: Material(
                color: color,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onClear,
                  child: SizedBox(
                    width: AlmanacSizes.navButtonSize,
                    height: AlmanacSizes.navButtonSize,
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          if (showTimeLabel)
            Positioned(
              top: top,
              left: 0,
              right: 0,
              height: height,
              child: IgnorePointer(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final start = formatWeekMinutesLabel(startMinutes);
                    final end = formatWeekMinutesLabel(endMinutes);
                    final style = weekHourLabelTextStyle(
                      Theme.of(context).textTheme,
                      color: Colors.white,
                      fontSize: weekHourLabelFontSize(axis.hourHeight),
                    );
                    final label = weekWrapTimeRange(
                      '$start–$end',
                      style: style,
                      maxWidth: constraints.maxWidth,
                    );
                    return Align(
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        softWrap: true,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    );
                  },
                ),
              ),
            ),
          if (onDurationMinutes != null)
            Positioned(
              top: bottom + 4,
              left: AlmanacSpacing.xs,
              right: AlmanacSpacing.xs,
              child: Wrap(
                spacing: 4,
                children: [
                  for (final minutes in const [15, 30, 60, 90])
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('$minutes'),
                      onPressed: () => onDurationMinutes!(minutes),
                    ),
                ],
              ),
            ),
          if (showHandles) ...[
            Positioned(
              top: top - kWeekHourResizeHandleExtent / 2,
              left: 0,
              child: _Handle(
                key: startHandleKey,
                color: color,
                onDragUpdate: onStartHandleDrag,
                onDragEnd: onHandleDragEnd,
              ),
            ),
            Positioned(
              top: bottom - kWeekHourResizeHandleExtent / 2,
              right: 0,
              child: _Handle(
                key: endHandleKey,
                color: color,
                onDragUpdate: onEndHandleDrag,
                onDragEnd: onHandleDragEnd,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({
    super.key,
    required this.color,
    this.onDragUpdate,
    this.onDragEnd,
  });

  final Color color;
  final GestureDragUpdateCallback? onDragUpdate;
  final VoidCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory>{
        if (onDragUpdate != null)
          WeekImmediatePanGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                WeekImmediatePanGestureRecognizer
              >(() => WeekImmediatePanGestureRecognizer(), (instance) {
                instance.onDown = (details) {
                  onDragUpdate!(
                    DragUpdateDetails(
                      globalPosition: details.globalPosition,
                      delta: Offset.zero,
                    ),
                  );
                };
                instance.onUpdate = onDragUpdate;
                instance.onEnd = onDragEnd == null ? null : (_) => onDragEnd!();
                instance.onCancel = onDragEnd;
              }),
      },
      child: SizedBox(
        width: kWeekHourResizeHandleExtent,
        height: kWeekHourResizeHandleExtent,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: Theme.of(context).colorScheme.surface,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: const SizedBox(
              width: kWeekResizeHandleSize,
              height: kWeekResizeHandleSize,
            ),
          ),
        ),
      ),
    );
  }
}
