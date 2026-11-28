import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../calendar_types.dart';
import '../../event_display_info.dart';
import '../../event_profile_visual.dart';
import '../../event_time_utils.dart';
import '../chrome/event_day_markers.dart';
import 'week_event_cell_contour.dart';
import 'week_hour_axis.dart';
import 'week_hour_grid.dart';
import 'week_ui_tokens.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
/// Timed-событие: заливка ячеек сетки + компактный текст поверх.
/// Без [axis] (all-day) — обычная карточка. Смены — только заливка.
class WeekHourEventTile extends StatelessWidget {
  const WeekHourEventTile({
    super.key,
    required this.event,
    required this.activeProfileId,
    this.onTap,
    this.onLongPress,
    this.axis,
    this.startMinutes,
    this.endMinutes,
    this.profileSeedColor,
    this.profileLabel,
    this.locked = false,
    this.armed = false,
    this.contentMaxWidth,
    this.interactive = true,
  });

  final AppEvent event;
  final String activeProfileId;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool interactive;
  final WeekHourAxis? axis;
  final int? startMinutes;
  final int? endMinutes;
  final Color? profileSeedColor;
  final String? profileLabel;
  final bool locked;
  final bool armed;

  /// When cascading, clip title/time to this width (fill can be wider).
  final double? contentMaxWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final markerColor = eventMarkerColor(event, activeProfileId);
    final foreign = isForeignProfileEvent(event, activeProfileId);
    final opacity = eventProfileCardOpacity(event, activeProfileId);
    final display = EventDisplayInfo.from(
      event,
      l10n,
      profileLabel: foreign ? profileLabel : null,
      omitEventTime: true,
      omitChecklistProgress: true,
      compactMetaLabels: true,
    );
    final showLock = interactive && locked && !armed;
    final isShift = event.isFromWorkSchedule;
    final tint = eventSurfaceTint(
      event,
      activeProfileId,
      alpha: isShift ? 0.55 : 0.42,
    );
    final surface = Color.alphaBlend(tint, scheme.surface);
    final gridAxis = axis;
    final start = startMinutes;
    final end = endMinutes;
    final useCellFill = gridAxis != null && start != null && end != null;
    final kindIcon = eventDayMarkerIconFor(event);
    final tooltip = display.tooltipMessage(l10n);

    if (!useCellFill) {
      final body = Padding(
        padding: const EdgeInsets.fromLTRB(8, 2, 4, 2),
        child: _TileBody(
          scheme: scheme,
          showLock: showLock,
          lockLabel: l10n.weekEventLocked,
          kindIcon: kindIcon,
          timeText: event.isTimed && event.startTime.isNotEmpty
              ? formatEventTimeRange(event)
              : null,
          fontSize: kWeekHourLabelFontSize,
          tooltip: tooltip,
        ),
      );
      return Material(
        color: surface,
        elevation: interactive && armed ? AlmanacElevation.raised : 0,
        shadowColor: scheme.shadow.withValues(alpha: 0.28),
        borderRadius: AlmanacRadius.control,
        clipBehavior: Clip.antiAlias,
        child: Opacity(
          opacity: isShift ? 1 : (showLock ? opacity * 0.82 : opacity),
          child: interactive
              ? InkWell(
                  onTap: onTap,
                  onLongPress: onLongPress,
                  splashColor: markerColor.withValues(alpha: 0.12),
                  child: body,
                )
              : IgnorePointer(child: body),
        ),
      );
    }

    final originY = gridAxis.yForMinutes(start);
    final firstCell = weekHourSegmentsOverlappingRange(
      axis: gridAxis,
      startMinutes: start,
      endMinutes: end,
    ).firstOrNull;
    final contentTop = firstCell == null
        ? 0.0
        : (firstCell.y - originY).clamp(0.0, double.infinity);
    final spanHeight = (gridAxis.yForMinutes(end) - originY).clamp(
      kWeekHourMinEventHeight,
      gridAxis.totalHeight,
    );
    final hourH = gridAxis.hourHeight;
    final fontSize = weekHourLabelFontSize(hourH);
    final lineH = fontSize * 1.2;
    final iconSize = weekTileKindIconSize(fontSize);
    final stackedBlock = iconSize + 2 + lineH * 2 + 4;
    final contentHeight = firstCell == null
        ? math.max(kWeekHourMinEventHeight, stackedBlock)
        : math.min(
            spanHeight,
            math.max(
              firstCell.height,
              math.max(
                stackedBlock,
                hourH *
                    (spanHeight >= hourH * WeekUiTokens.tileTwoLineHours
                        ? 2
                        : 1),
              ),
            ),
          );
    final narrow =
        contentMaxWidth != null &&
        contentMaxWidth! < WeekUiTokens.tileNarrowContentWidth;
    // Work-schedule underlay: fill only, no title/time.
    final hideText =
        isShift ||
        (contentMaxWidth != null &&
            contentMaxWidth! < WeekUiTokens.tileHideTextWidth);
    final String? timeText;
    if (isShift || !event.isTimed) {
      timeText = null;
    } else if (start != null && end != null) {
      timeText = formatMinutesAsTimeRange(start, end);
    } else {
      timeText = formatEventTimeRange(event);
    }

    final fill = Opacity(
      opacity: isShift ? 1 : (showLock ? opacity * 0.82 : opacity),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: WeekEventCellContourPainter(
                axis: gridAxis,
                startMinutes: start,
                endMinutes: end,
                color: surface,
                originY: originY,
              ),
            ),
          ),
          if (!hideText)
            Positioned(
              top: contentTop,
              left: 4,
              width: contentMaxWidth == null
                  ? null
                  : (contentMaxWidth! - 4).clamp(8.0, double.infinity),
              right: contentMaxWidth == null ? 4 : null,
              height: contentHeight,
              child: ClipRect(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 2, 2, 2),
                  child: _TileBody(
                    scheme: scheme,
                    showLock: showLock && !narrow,
                    lockLabel: l10n.weekEventLocked,
                    kindIcon: kindIcon,
                    timeText: timeText,
                    fontSize: fontSize,
                    tooltip: tooltip,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (!interactive) {
      return IgnorePointer(child: fill);
    }
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        splashColor: markerColor.withValues(alpha: 0.12),
        child: fill,
      ),
    );
  }
}

class _TileBody extends StatelessWidget {
  const _TileBody({
    required this.scheme,
    required this.showLock,
    required this.lockLabel,
    required this.kindIcon,
    required this.timeText,
    required this.fontSize,
    required this.tooltip,
  });

  final ColorScheme scheme;
  final bool showLock;
  final String lockLabel;
  final IconData kindIcon;
  final String? timeText;
  final double fontSize;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final style = weekHourLabelTextStyle(
      Theme.of(context).textTheme,
      color: scheme.onSurface,
      fontSize: fontSize,
    );
    final stacked = weekStackedTimeRangeLines(timeText);
    return Semantics(
      label: tooltip,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final iconSize = weekTileKindIconSize(fontSize);
          final maxW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 240.0;
          final canShowIcon = maxW >= iconSize;
          final canShowLock = showLock && maxW >= iconSize + 16;
          final timeStyle = style.copyWith(height: 1.15);
          final column = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canShowIcon)
                    Icon(
                      kindIcon,
                      size: iconSize,
                      color: scheme.onSurface,
                    ),
                  if (canShowLock)
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Icon(
                        Icons.lock_outline,
                        size: 11,
                        color: scheme.onSurfaceVariant,
                        semanticLabel: lockLabel,
                      ),
                    ),
                ],
              ),
              if (stacked != null) ...[
                Text(
                  stacked.startLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: timeStyle,
                ),
                Text(
                  stacked.endLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: timeStyle,
                ),
              ],
            ],
          );
          if (!constraints.maxHeight.isFinite) return column;
          return FittedBox(
            alignment: Alignment.topLeft,
            fit: BoxFit.scaleDown,
            child: column,
          );
        },
      ),
    );
  }
}
