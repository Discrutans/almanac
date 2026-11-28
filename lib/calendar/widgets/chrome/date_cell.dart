import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../data/holidays/russian_holidays.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../calendar_entry_capabilities.dart';
import '../../calendar_event_index.dart';
import '../../calendar_types.dart';
import 'event_day_markers.dart';

/// Единый размер ячеек дат во всех видах календаря.
class DateCellLayout {
  DateCellLayout._();

  static const double minCellSide = 44;
  static const double maxCellSide = 56;

  /// Сколько дней показывает недельная карусель на узких экранах.
  static const int weekCarouselVisibleDays = 3;

  static const int weekVisibleDaysWeek = 7;
  static const int weekVisibleDaysCompact = 3;

  static int clampWeekVisibleDays(int value) => value == weekVisibleDaysCompact
      ? weekVisibleDaysCompact
      : weekVisibleDaysWeek;

  /// Ширина одной колонки (совпадает с [WeekdayHeader]).
  static double columnWidth(double viewportWidth) => viewportWidth / 7;

  /// Высота строки ячеек (квадрат на узких экранах, ограничена сверху).
  static double cellSide(double viewportWidth) {
    return columnWidth(viewportWidth).clamp(minCellSide, maxCellSide);
  }

  static bool isCompact(double viewportWidth) {
    return AlmanacBreakpoints.isMobile(viewportWidth) ||
        columnWidth(viewportWidth) < 48;
  }

  /// Включать ли недельную карусель: все 7 узких колонок не помещаются с запасом.
  static bool useWeekCarousel(double viewportWidth) {
    return isCompact(viewportWidth);
  }

  /// Ширина одной колонки в режиме карусели (видно [visibleDays] дней).
  ///
  /// [hourGutter] — фиксированная ось времени слева; колонки делят остаток.
  static double weekCarouselColumnWidth(
    double viewportWidth, {
    int visibleDays = weekCarouselVisibleDays,
    double hourGutter = 0,
  }) {
    if (viewportWidth <= 0) return minCellSide;
    final days = clampWeekVisibleDays(visibleDays);
    final usable = viewportWidth - hourGutter;
    if (usable <= 0) return minCellSide;
    return usable / days;
  }
}

/// Ячейка даты: мягкий фон, обводка «сегодня»/выбора и маркеры событий.
class DateCell extends StatelessWidget {
  const DateCell({
    super.key,
    required this.date,
    required this.onTap,
    this.onLongPress,
    this.inFocusedMonth = true,
    this.selected = false,
    this.events = const [],
    this.showWeekday = false,
    this.compact = false,
    this.activeProfileId,
    this.holiday,
    this.colorFilterActive = false,
    this.matchesColorFilter = true,
    this.onEventDropped,
  });

  final DateTime date;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool inFocusedMonth;
  final bool selected;
  final bool showWeekday;
  final bool compact;
  final List<AppEvent> events;
  final String? activeProfileId;
  final RussianHoliday? holiday;
  final bool colorFilterActive;
  final bool matchesColorFilter;
  final void Function(AppEvent event, DateTime date)? onEventDropped;

  List<AppEvent> get _orderedEvents {
    if (activeProfileId == null || events.isEmpty) return events;
    return prioritizeEventsForProfile(events, activeProfileId!);
  }

  bool get hasEvents => events.isNotEmpty;
  bool get isWeekend =>
      date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
  bool get isHoliday => holiday != null;
  bool get isDayOff => isWeekend || isHoliday;
  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  static const int _maxMarkers = 3;
  static const double holidayStarSize = 16;
  static const double holidayStarSizeCompact = 13;

  /// Высота нижней полосы маркеров — одинакова у всех ячеек сетки.
  static double markersBandHeight(bool compact) {
    return eventDayMarkersBandHeight(
      compact: compact,
      style: EventDayMarkerStyle.dots,
      maxVisible: _maxMarkers,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final almanac = context.almanacColors;
    final radius = compact ? AlmanacRadius.sm : AlmanacRadius.md;
    final dimmed = colorFilterActive && hasEvents && !matchesColorFilter;

    final highlight = context.profileHighlight;
    final backgroundColor = _cellBackground(colorScheme, almanac, highlight);
    final markersHeight = markersBandHeight(compact);
    final borderWidth = 1.5;

    final cell = SizedBox.expand(
      child: RepaintBoundary(
        child: Opacity(
          opacity: dimmed ? 0.38 : 1,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(radius),
              splashColor: highlight.accentEnd.withValues(alpha: 0.12),
              highlightColor: highlight.accentStart.withValues(alpha: 0.08),
              child: Padding(
                padding: EdgeInsets.all(compact ? 1.0 : 2.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: isToday
                          ? highlight.accentEnd
                          : selected
                          ? highlight.accentEnd.withValues(alpha: 0.45)
                          : Colors.transparent,
                      width: isToday ? 2 : borderWidth,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 2 : AlmanacSpacing.xxs,
                      vertical: compact ? 2 : AlmanacSpacing.xxs,
                    ),
                    child: LayoutBuilder(
                      builder: (context, cellConstraints) {
                        final showMarkers =
                            cellConstraints.maxHeight >= markersHeight + 8;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: _DayNumberBadge(
                                      day: date.day,
                                      selected: selected,
                                      inFocusedMonth: inFocusedMonth,
                                      isDayOff: isDayOff,
                                      isToday: isToday,
                                      compact: compact,
                                      highlightColor: highlight.accentEnd,
                                      colorScheme: colorScheme,
                                      weekendColor: almanac.weekend,
                                      mutedColor: almanac.muted,
                                    ),
                                  ),
                                ),
                                if (showMarkers)
                                  SizedBox(
                                    height: markersHeight,
                                    child: hasEvents && inFocusedMonth
                                        ? Align(
                                            alignment: Alignment.bottomCenter,
                                            child: EventDayMarkers(
                                              events: _orderedEvents,
                                              compact: compact,
                                              selected: selected,
                                              activeProfileId: activeProfileId,
                                              maxVisible: _maxMarkers,
                                              showOverflowCount: true,
                                              style: EventDayMarkerStyle.dots,
                                            ),
                                          )
                                        : null,
                                  ),
                              ],
                            ),
                            if (holiday != null && inFocusedMonth)
                              Positioned(
                                top: compact ? -1 : 0,
                                right: compact ? -1 : 0,
                                child: HolidayStarMark(
                                  key: ValueKey(
                                    'holiday-star-${date.year}-${date.month}-${date.day}',
                                  ),
                                  size: compact
                                      ? holidayStarSizeCompact
                                      : holidayStarSize,
                                  color: almanac.weekend,
                                  halo: colorScheme.surface,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final movable = _orderedEvents.where((event) {
      return event.capabilities.canDragInWeekView;
    }).firstOrNull;
    Widget wrapped = cell;
    if (holiday != null && inFocusedMonth) {
      wrapped = Tooltip(message: holiday!.name, child: wrapped);
    }
    if (movable != null && onEventDropped != null) {
      wrapped = LongPressDraggable<AppEvent>(
        data: movable,
        feedback: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(radius),
          child: SizedBox(
            width: 36,
            height: 36,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: movable.color,
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
          ),
        ),
        child: wrapped,
      );
    }
    if (onEventDropped == null) return wrapped;
    return DragTarget<AppEvent>(
      onWillAcceptWithDetails: (details) {
        return !isSameCalendarDay(details.data.start, date);
      },
      onAcceptWithDetails: (details) => onEventDropped!(details.data, date),
      builder: (context, candidate, rejected) {
        if (candidate.isEmpty) return wrapped;
        return DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: highlight.accentEnd, width: 2),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: wrapped,
        );
      },
    );
  }

  Color _cellBackground(
    ColorScheme colorScheme,
    AlmanacColors almanac,
    ProfileHighlightColors highlight,
  ) {
    if (!inFocusedMonth) return Colors.transparent;

    if (hasEvents) {
      return eventDayBackgroundTint(
        events: events,
        colorScheme: colorScheme,
        selected: selected,
        inFocusedMonth: inFocusedMonth,
        activeProfileId: activeProfileId,
        selectionColor: highlight.accentEnd,
      );
    }

    if (isDayOff) {
      return almanac.weekend.withValues(alpha: 0.12);
    }

    if (selected) {
      return highlight.accentEnd.withValues(alpha: 0.1);
    }

    return colorScheme.surfaceContainerHighest.withValues(alpha: 0.22);
  }
}

class _DayNumberBadge extends StatelessWidget {
  const _DayNumberBadge({
    required this.day,
    required this.selected,
    required this.inFocusedMonth,
    required this.isDayOff,
    required this.isToday,
    required this.compact,
    required this.highlightColor,
    required this.colorScheme,
    required this.weekendColor,
    required this.mutedColor,
  });

  final int day;
  final bool selected;
  final bool inFocusedMonth;
  final bool isDayOff;
  final bool isToday;
  final bool compact;
  final Color highlightColor;
  final ColorScheme colorScheme;
  final Color weekendColor;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    final textColor = selected || isToday
        ? highlightColor
        : !inFocusedMonth
        ? mutedColor.withValues(alpha: 0.55)
        : isDayOff
        ? weekendColor
        : colorScheme.onSurface;

    return Text(
      '$day',
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: textColor,
        fontSize: compact ? 11 : 14,
        fontWeight: isToday || selected || isDayOff
            ? FontWeight.w800
            : FontWeight.w600,
        height: 1,
      ),
    );
  }
}

/// Пятиконечная звезда праздника: читаемые лучи, крупнее иконки-глифа.
class HolidayStarMark extends StatelessWidget {
  const HolidayStarMark({
    super.key,
    required this.color,
    required this.size,
    this.halo,
  });

  final Color color;
  final double size;
  final Color? halo;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: HolidayStarPainter(color: color, halo: halo),
      ),
    );
  }
}

class HolidayStarPainter extends CustomPainter {
  const HolidayStarPainter({required this.color, this.halo});

  final Color color;
  final Color? halo;

  @override
  void paint(Canvas canvas, Size size) {
    final path = holidayStarPath(size);
    final haloColor = halo;
    if (haloColor != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = haloColor.withValues(alpha: 0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.6, size.width * 0.12)
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.9, size.width * 0.06)
        ..strokeJoin = StrokeJoin.miter
        ..strokeMiterLimit = 3
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant HolidayStarPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.halo != halo;
  }
}

Path holidayStarPath(Size size) {
  final cx = size.width / 2;
  final cy = size.height / 2;
  final outer = math.min(size.width, size.height) / 2;
  final inner = outer * 0.4;
  final path = Path();
  for (var i = 0; i < 5; i++) {
    final outerAngle = -math.pi / 2 + i * 2 * math.pi / 5;
    final innerAngle = outerAngle + math.pi / 5;
    final ox = cx + outer * math.cos(outerAngle);
    final oy = cy + outer * math.sin(outerAngle);
    final ix = cx + inner * math.cos(innerAngle);
    final iy = cy + inner * math.sin(innerAngle);
    if (i == 0) {
      path.moveTo(ox, oy);
    } else {
      path.lineTo(ox, oy);
    }
    path.lineTo(ix, iy);
  }
  path.close();
  return path;
}
