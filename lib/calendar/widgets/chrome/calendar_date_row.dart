import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'calendar_day_badge.dart';
import 'date_cell.dart';

/// Строка ячеек дат: 7 в месяце / 7-дневной неделе, 3 в компактной неделе.
class CalendarDateRow extends StatelessWidget {
  const CalendarDateRow({
    super.key,
    required this.children,
    this.compact = false,
    this.useBadgeHeight = false,
  });

  final List<Widget> children;
  final bool compact;

  /// Высота строки под [CalendarDayBadge] (неделя); иначе — под [DateCell] (месяц).
  final bool useBadgeHeight;

  @override
  Widget build(BuildContext context) {
    assert(children.isNotEmpty, 'CalendarDateRow expects at least one cell');

    return LayoutBuilder(
      builder: (context, constraints) {
        final naturalHeight = useBadgeHeight
            ? CalendarDayBadgeLayout.weekStripHeightFromViewport(
                constraints.maxWidth,
              )
            : DateCellLayout.cellSide(constraints.maxWidth);
        final rowHeight = constraints.maxHeight.isFinite
            ? math.min(naturalHeight, constraints.maxHeight)
            : naturalHeight;

        return SizedBox(
          height: rowHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final child in children) Expanded(child: child),
            ],
          ),
        );
      },
    );
  }
}
