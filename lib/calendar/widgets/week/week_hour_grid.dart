import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/almanac_tokens.dart';
import '../../calendar_event_index.dart';
import 'week_hour_axis.dart';

/// Подпись часа: `08:00` у верха блока.
String formatWeekHourLabel(int hour) {
  if (hour < 0 || hour >= 24) return '';
  return '${hour.toString().padLeft(2, '0')}:00';
}

String formatWeekMinutesLabel(int minutes) {
  final clamped = minutes.clamp(0, 24 * 60);
  if (clamped >= 24 * 60) return '24:00';
  final hour = clamped ~/ 60;
  final minute = clamped % 60;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// Same typeface as hour chips. Used by event tiles and drop-preview labels.
TextStyle weekHourLabelTextStyle(
  TextTheme theme, {
  required Color color,
  required double fontSize,
  FontWeight fontWeight = FontWeight.w600,
}) {
  return (theme.labelSmall ?? const TextStyle()).copyWith(
    color: color,
    fontSize: fontSize,
    height: 1.2,
    fontWeight: fontWeight,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// `08:15–09:45` → две строки под иконкой: `08:15 -` / `09:45`.
({String startLine, String endLine})? weekStackedTimeRangeLines(String? range) {
  if (range == null || range.isEmpty) return null;
  final first = range.split(',').first.trim();
  final dash = first.indexOf('–');
  if (dash < 0) return null;
  final start = first.substring(0, dash).trim();
  final end = first.substring(dash + 1).trim();
  if (start.isEmpty || end.isEmpty) return null;
  return (startLine: '$start -', endLine: end);
}

double weekTileKindIconSize(double fontSize) {
  return (fontSize * 1.7).clamp(18.0, 24.0);
}

/// `10:00–11:00` stays one line when it fits; otherwise wraps after the dash.
String weekWrapTimeRange(
  String range, {
  required TextStyle style,
  required double maxWidth,
}) {
  if (range.isEmpty || maxWidth <= 0 || !range.contains('–')) return range;
  final painter = TextPainter(
    text: TextSpan(text: range, style: style),
    maxLines: 1,
    textDirection: TextDirection.ltr,
  )..layout(minWidth: 0, maxWidth: double.infinity);
  final overflow = painter.width > maxWidth;
  painter.dispose();
  if (!overflow) return range;
  final dash = range.indexOf('–');
  return '${range.substring(0, dash + 1)}\n${range.substring(dash + 1)}';
}

List<double> weekHourGridHourYs(WeekHourAxis axis) {
  return [
    for (final segment in axis.segments)
      if (segment.isHour) segment.y,
    if (axis.segments.isNotEmpty) axis.totalHeight,
  ];
}

List<double> weekHourGridHalfHourYs(WeekHourAxis axis) {
  return [
    for (final segment in axis.segments)
      if (segment.isHour) segment.y + segment.height / 2,
  ];
}

class WeekHourGridLines extends StatelessWidget {
  const WeekHourGridLines({
    super.key,
    required this.axis,
    this.monolithic = false,
  });

  final WeekHourAxis axis;

  /// Одна непрерывная плоскость на всю ширину (wide week), без стыков по дням.
  final bool monolithic;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size(double.infinity, axis.totalHeight),
      painter: _WeekHourGridPainter(
        axis: axis,
        cellColor: scheme.surfaceContainerHighest,
        borderColor: scheme.outlineVariant.withValues(alpha: 0.35),
        halfHourColor: scheme.outlineVariant.withValues(alpha: 0.18),
        monolithic: monolithic,
      ),
    );
  }
}

class _WeekHourGridPainter extends CustomPainter {
  _WeekHourGridPainter({
    required this.axis,
    required this.cellColor,
    required this.borderColor,
    required this.halfHourColor,
    this.monolithic = false,
  });

  final WeekHourAxis axis;
  final Color cellColor;
  final Color borderColor;
  final Color halfHourColor;
  final bool monolithic;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = cellColor;
    final border = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final halfPaint = Paint()
      ..color = halfHourColor
      ..strokeWidth = 1;
    final radius = Radius.circular(
      weekHourCellRadiusFor(axis.hourHeight - 2 * kWeekHourCellInset),
    );

    for (final segment in axis.segments) {
      if (!segment.isHour) continue;
      final Rect rect;
      final RRect rrect;
      if (monolithic) {
        const inset = kWeekHourCellInset;
        final height = (segment.height - inset * 2).clamp(4.0, segment.height);
        rect = Rect.fromLTWH(0, segment.y + inset, size.width, height);
        rrect = RRect.fromRectAndCorners(
          rect,
          topLeft: radius,
          bottomLeft: radius,
          topRight: radius,
          bottomRight: radius,
        );
      } else {
        rect = weekHourCellRect(segment: segment, width: size.width);
        rrect = RRect.fromRectAndRadius(rect, radius);
      }
      canvas.drawRRect(rrect, fill);
      canvas.drawRRect(rrect, border);
      final midY = segment.y + segment.height / 2;
      canvas.drawLine(
        Offset(rect.left + 4, midY),
        Offset(rect.right - 4, midY),
        halfPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WeekHourGridPainter oldDelegate) {
    return oldDelegate.axis != axis ||
        oldDelegate.cellColor != cellColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.halfHourColor != halfHourColor ||
        oldDelegate.monolithic != monolithic;
  }
}

/// Zoom factor for hour labels relative to the default hour row height.
double weekHourLabelZoom(double hourHeight) {
  return (hourHeight / kWeekHourHeight).clamp(
    kWeekHourHeightMin / kWeekHourHeight,
    kWeekHourHeightMax / kWeekHourHeight,
  );
}

/// Font size that stays readable when the week grid is pinched.
///
/// Base is [TextTheme.labelSmall] (11) plus one point, then zoom.
const double kWeekHourLabelFontSize = 12;

double weekHourLabelFontSize(double hourHeight) {
  return (kWeekHourLabelFontSize * weekHourLabelZoom(hourHeight)).clamp(
    11.0,
    14.0,
  );
}

/// Horizontal slot for `HH:00` chips (scales with zoom so text never wraps).
double weekHourLabelSlotWidth(double hourHeight) {
  return (54.0 * weekHourLabelZoom(hourHeight)).clamp(48.0, 68.0);
}

List<int> weekHourHighlightMinutes({
  int? liveMinutes,
  int? rangeStartMinutes,
  int? rangeEndMinutes,
}) {
  var start = rangeStartMinutes;
  var end = rangeEndMinutes;
  if (liveMinutes != null && start != null && end != null) {
    final closerToStart =
        (liveMinutes - start).abs() <= (liveMinutes - end).abs();
    if (closerToStart) {
      start = liveMinutes;
    } else {
      end = liveMinutes;
    }
  }
  final out = <int>[];
  void add(int? minutes) {
    if (minutes == null || out.contains(minutes)) return;
    out.add(minutes);
  }

  add(start);
  add(end);
  if (start == null && end == null) add(liveMinutes);
  return out;
}

/// Проверено 2026-11-03: не менять без явного запроса.
/// Чипы часов: белый текст, scaled radius, обводка акцента на краях диапазона.
/// Ось карусели полная: подписи не прячутся под событиями левого дня.
class WeekHourLabels extends StatelessWidget {
  const WeekHourLabels({
    super.key,
    required this.axis,
    this.liveMinutes,
    this.rangeStartMinutes,
    this.rangeEndMinutes,
    this.maxWidth,
    this.transparent = false,
    this.showRangeChips = true,
    this.obscuredRanges = const [],
  });

  final WeekHourAxis axis;
  final int? liveMinutes;
  final int? rangeStartMinutes;
  final int? rangeEndMinutes;
  final double? maxWidth;
  final bool transparent;
  final bool showRangeChips;
  final List<(int, int)> obscuredRanges;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final slotWidth = maxWidth ?? weekHourLabelSlotWidth(axis.hourHeight);
    final compact = slotWidth < 40;
    final fontSize = weekHourLabelFontSize(axis.hourHeight);
    final padH = compact
        ? 1.0
        : (2.5 * weekHourLabelZoom(axis.hourHeight)).clamp(2.0, 4.0);
    final padV = compact
        ? 1.0
        : (1.5 * weekHourLabelZoom(axis.hourHeight)).clamp(1.0, 3.0);
    final markHeight = fontSize + padV * 2 + 2;
    final highlights = weekHourHighlightMinutes(
      liveMinutes: liveMinutes,
      rangeStartMinutes: rangeStartMinutes,
      rangeEndMinutes: rangeEndMinutes,
    );
    final highlightYs = [
      for (final minutes in highlights) axis.yForMinutes(minutes),
    ];
    final theme = Theme.of(context).textTheme;
    final hourStyle = weekHourLabelTextStyle(
      theme,
      color: scheme.onSurface,
      fontSize: fontSize,
    );
    final rangeStyle = weekHourLabelTextStyle(
      theme,
      color: Colors.white,
      fontSize: fontSize,
    );
    final hourFill = scheme.surfaceContainerHighest;
    final hourBorder = scheme.outline.withValues(alpha: 0.35);
    final chipRadius = weekHourCellRadiusFor(markHeight);
    return IgnorePointer(
      child: SizedBox(
        width: slotWidth,
        height: axis.totalHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final segment in axis.segments)
              if (segment.isHour &&
                  formatWeekHourLabel(segment.hour).isNotEmpty &&
                  !_hourObscuredByRanges(segment, obscuredRanges) &&
                  !_hourLabelCollides(
                    hourTop: segment.y,
                    highlightYs: highlightYs,
                    chipHeight: markHeight,
                  ))
                Positioned(
                  left: 0,
                  width: slotWidth,
                  top: segment.y - markHeight / 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        right: kWeekHourLabelRightPad,
                      ),
                      child: _WeekHourLabelChip(
                        text: formatWeekHourLabel(segment.hour),
                        style: hourStyle,
                        padH: padH,
                        padV: padV,
                        fill: hourFill,
                        border: hourBorder,
                        radius: chipRadius,
                      ),
                    ),
                  ),
                ),
            for (final minutes in highlights)
              if (showRangeChips || minutes == liveMinutes)
                Positioned(
                  key: ValueKey('week-axis-time-$minutes'),
                  left: 0,
                  width: slotWidth,
                  top: axis.yForMinutes(minutes) - markHeight / 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        right: kWeekHourLabelRightPad,
                      ),
                      child: _WeekHourLabelChip(
                        text: formatWeekMinutesLabel(minutes),
                        style: rangeStyle,
                        padH: padH,
                        padV: padV,
                        fill: scheme.primary,
                        border: scheme.primary,
                        radius: chipRadius,
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

bool _hourObscuredByRanges(WeekHourSegment segment, List<(int, int)> ranges) {
  if (!segment.isHour || ranges.isEmpty) return false;
  final hourStart = segment.startHour * 60;
  final hourEnd = segment.endHourExclusive * 60;
  for (final range in ranges) {
    final start = range.$1 <= range.$2 ? range.$1 : range.$2;
    final end = range.$1 <= range.$2 ? range.$2 : range.$1;
    if (hourStart < end && hourEnd > start) return true;
  }
  return false;
}

bool _hourLabelCollides({
  required double hourTop,
  required List<double> highlightYs,
  required double chipHeight,
}) {
  for (final y in highlightYs) {
    if ((y - hourTop).abs() < chipHeight) return true;
  }
  return false;
}

class _WeekHourLabelChip extends StatelessWidget {
  const _WeekHourLabelChip({
    required this.text,
    required this.style,
    required this.padH,
    required this.padV,
    required this.fill,
    required this.border,
    this.transparent = false,
    this.halo,
    this.radius = 4,
  });

  final String text;
  final TextStyle? style;
  final double padH;
  final double padV;
  final Color fill;
  final Color border;
  final bool transparent;
  final Color? halo;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.clip,
      textAlign: TextAlign.right,
      style: style?.copyWith(
        shadows: halo == null
            ? null
            : [
                Shadow(color: halo!.withValues(alpha: 0.92), blurRadius: 8),
                Shadow(color: halo!.withValues(alpha: 0.7), blurRadius: 3),
              ],
      ),
    );
    final padded = Padding(
      padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
      child: label,
    );
    if (transparent) return padded;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: 1),
      ),
      child: padded,
    );
  }
}

/// Красная линия «сейчас» на сегодняшней колонке.
class WeekNowLine extends StatefulWidget {
  const WeekNowLine({super.key, required this.axis, required this.date});

  static const lineKey = ValueKey('week-now-line');
  static const dotKey = ValueKey('week-now-dot');

  final WeekHourAxis axis;
  final DateTime date;

  @override
  State<WeekNowLine> createState() => _WeekNowLineState();
}

class _WeekNowLineState extends State<WeekNowLine> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!isSameCalendarDay(widget.date, DateTime.now())) {
      return const SizedBox.shrink();
    }
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;
    final y = weekNowLineY(widget.axis, minutes);
    if (y == null) {
      // Now falls in a collapsed gutter — hide rather than misplace.
      return const SizedBox.shrink();
    }
    final color = AlmanacBrand.accentEnd;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: y - 0.5,
          height: 1,
          child: ColoredBox(key: WeekNowLine.lineKey, color: color),
        ),
        Positioned(
          left: -3,
          top: y - 3.5,
          child: DecoratedBox(
            key: WeekNowLine.dotKey,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const SizedBox(width: 7, height: 7),
          ),
        ),
      ],
    );
  }
}
