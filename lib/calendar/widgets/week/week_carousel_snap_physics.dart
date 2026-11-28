import 'package:flutter/material.dart';
import '../../calendar_event_index.dart';
import '../../calendar_month_grid.dart';

/// Горизонтальная прокрутка недельной карусели с фиксацией по колонке дня.
///
/// И 3-, и 7-дневный вид snap'ают одну колонку. Программное «привести
/// день в кадр» — [WeekCamera.offsetToRevealDayIndex].
/// Порог «сильного» fling для перехода через дополнительную колонку.
const weekCarouselStrongFlingVelocity = 1200.0;

/// Порог протяжки при отпускании пальца у края для перехода на соседнюю неделю.
const weekCarouselEdgeReleasePullThreshold = 24.0;

/// Длительность программной прокрутки при смене страницы (не влияет на snap жеста).
const weekCarouselWeekTransitionDuration = Duration(milliseconds: 180);

/// Максимальный индекс дня недели (пн=0 … вс=6) для snap карусели.
const weekCarouselMaxWeekDayIndex = 6;

/// Недель до выбранной в непрерывной ленте (запас, чтобы не пересобирать список).
const weekCarouselWindowWeeksBehind = WeekLoadWindow.weeksBehind;

/// Недель после выбранной в непрерывной ленте.
const weekCarouselWindowWeeksAhead = WeekLoadWindow.weeksAhead;

/// Если выбранная неделя ближе к краю окна — сдвигаем ленту.
const weekCarouselWindowShiftMarginWeeks = 3;

/// Понедельник, с которого начинается окно карусели вокруг [selectedDate].
DateTime weekCarouselWindowStartFor(
  DateTime selectedDate, {
  int weeksBehind = weekCarouselWindowWeeksBehind,
}) {
  final weekStart = calendarWeekStartMonday(selectedDate);
  return calendarDayKey(weekStart.subtract(Duration(days: 7 * weeksBehind)));
}

/// Непрерывные дни окна карусели (без разрывов между неделями).
List<DateTime> weekCarouselWindowDates({
  required DateTime windowStart,
  int weeksBehind = weekCarouselWindowWeeksBehind,
  int weeksAhead = weekCarouselWindowWeeksAhead,
}) {
  final count = 7 * (weeksBehind + 1 + weeksAhead);
  return List.generate(
    count,
    (index) => calendarDayKey(windowStart.add(Duration(days: index))),
  );
}

bool weekCarouselWindowNeedsShift({
  required DateTime windowStart,
  required DateTime selectedDate,
  int weeksBehind = weekCarouselWindowWeeksBehind,
  int weeksAhead = weekCarouselWindowWeeksAhead,
  int marginWeeks = weekCarouselWindowShiftMarginWeeks,
}) {
  final weekStart = calendarWeekStartMonday(selectedDate);

  final weeksFromStart = weekStart.difference(windowStart).inDays ~/ 7;
  final weekCount = weeksBehind + 1 + weeksAhead;
  return weeksFromStart < marginWeeks ||
      weeksFromStart > weekCount - 1 - marginWeeks;
}

/// Дни, которые считаются «текущим» окном: неделя (пн–вс) или 3 дня от выбранного.
List<DateTime> weekVisibleSpanDates(DateTime selectedDate, int visibleDays) {
  final days = visibleDays == 3 ? 3 : 7;
  if (days == 7) {
    final start = calendarWeekStartMonday(selectedDate);
    return List.generate(
      7,
      (index) => calendarDayKey(start.add(Duration(days: index))),
    );
  }
  final start = calendarDayKey(selectedDate);
  return List.generate(
    3,
    (index) => calendarDayKey(start.add(Duration(days: index))),
  );
}

/// Индекс левой видимой колонки при свободной (списочной) прокрутке.
int weekCarouselViewportStartIndex({
  required double offset,
  required double columnWidth,
  required int dayCount,
  required int visibleDays,
}) {
  if (columnWidth <= 0 || dayCount <= 0) return 0;
  final days = visibleDays < 1 ? 1 : visibleDays;
  final maxStart = dayCount > days ? dayCount - days : 0;
  return (offset / columnWidth).round().clamp(0, maxStart);
}

/// Колонки карусели. Подневная лента равноправна: ghost больше не
/// затемняет соседнюю календарную неделю.
List<({DateTime date, bool ghost})> weekCarouselLanes({
  required List<DateTime> dates,
  required DateTime selectedDate,
  int visibleDays = 7,
  int? viewportStartIndex,
}) {
  if (dates.isEmpty) return const [];
  assert(visibleDays > 0);
  return [for (final date in dates) (date: date, ghost: false)];
}

/// Колонки карусели: весь месяц; дни вне [selectedWeekDates] — «призраки».
List<({DateTime date, bool ghost})> weekCarouselMonthLanes(
  DateTime focusedMonth,
  List<DateTime> selectedWeekDates,
) {
  if (selectedWeekDates.isEmpty) return const [];
  return weekCarouselLanes(
    dates: monthGridDates(focusedMonth),
    selectedDate: selectedWeekDates.first,
    visibleDays: 7,
  );
}

/// Индекс колонки для даты в сетке месяца.
int weekCarouselLaneIndexForDate(List<DateTime> gridDates, DateTime date) {
  final index = gridDates.indexWhere((day) => isSameCalendarDay(day, date));
  return index < 0 ? 0 : index;
}

/// Максимальный snap-индекс для [laneCount] колонок и [visibleColumns] видимых.
int weekCarouselMaxSnapPage({
  required int laneCount,
  required int visibleColumns,
}) {
  if (laneCount <= visibleColumns) return 0;
  return laneCount - visibleColumns;
}

/// Горизонтальный отступ контента карусели — центрирует первый/последний день на min/max.
double weekCarouselHorizontalPadding({
  required double viewportDimension,
  required double columnWidth,
}) {
  if (viewportDimension <= 0 || columnWidth <= 0) return 0;
  return (viewportDimension - columnWidth) / 2;
}

/// Максимальное смещение прокрутки для [laneCount] колонок и [visibleColumns] видимых.
double weekCarouselMaxScrollOffset({
  required double columnWidth,
  required int laneCount,
  required int visibleColumns,
}) {
  if (columnWidth <= 0 || laneCount <= visibleColumns) return 0;
  return (laneCount - visibleColumns) * columnWidth;
}

/// Индекс центральной колонки при [visibleColumns] видимых днях.
int weekCarouselCenterColumnOffset({int visibleColumns = 3}) =>
    visibleColumns ~/ 2;

/// Три видимых дня карусели: вчера, центр, завтра.
List<DateTime> weekCarouselVisibleDatesAround(DateTime center) {
  final day = calendarDayKey(center);
  return [
    calendarDayKey(day.subtract(const Duration(days: 1))),
    day,
    calendarDayKey(day.add(const Duration(days: 1))),
  ];
}

/// Смещение прокрутки, при котором день [dayIndex] оказывается в центре viewport.
///
/// [pageAlign]: левый край страницы из [visibleColumns] колонок (7/3 дня).
double weekCarouselScrollOffsetForDayIndex({
  required int dayIndex,
  required double columnWidth,
  int visibleColumns = 3,
  bool pageAlign = false,
}) {
  if (columnWidth <= 0 || dayIndex < 0) return 0;
  if (pageAlign) {
    final pageSize = visibleColumns < 1 ? 1 : visibleColumns;
    final pageStart = (dayIndex ~/ pageSize) * pageSize;
    return pageStart * columnWidth;
  }
  final centerOffset = weekCarouselCenterColumnOffset(
    visibleColumns: visibleColumns,
  );
  return (dayIndex - centerOffset) * columnWidth;
}

/// Индекс дня в центре viewport по текущему смещению прокрутки.
int weekCarouselDayIndexForScrollOffset({
  required double offset,
  required double columnWidth,
  required int dayCount,
  int visibleColumns = 3,
  bool pageAlign = false,
  int selectedOffsetInPage = 0,
}) {
  if (columnWidth <= 0 || dayCount <= 0) return 0;
  if (pageAlign) {
    final pageSize = visibleColumns < 1 ? 1 : visibleColumns;
    final page = (offset / (columnWidth * pageSize)).round();
    final last = dayCount - 1;
    final start = (page * pageSize).clamp(0, last);
    return (start + selectedOffsetInPage).clamp(0, last);
  }
  final centerOffset = weekCarouselCenterColumnOffset(
    visibleColumns: visibleColumns,
  );

  final leftIndex = (offset / columnWidth).round();
  return (leftIndex + centerOffset).clamp(0, dayCount - 1);
}

/// Ширина viewport карусели по ширине колонки.
double weekCarouselViewportWidth(double columnWidth, {int visibleDays = 3}) {
  if (columnWidth <= 0 || visibleDays <= 0) return 0;
  return columnWidth * visibleDays;
}

ScrollPhysics weekCarouselSnapScrollPhysics(
  double columnWidth, {
  int minSnapPage = 0,
  int? maxSnapPage,
  int snapColumns = 1,
}) {
  if (columnWidth <= 0) return const ClampingScrollPhysics();
  return WeekCarouselSnapScrollPhysics(
    columnWidth: columnWidth,
    minSnapPage: minSnapPage,
    maxSnapPage: maxSnapPage,
    snapColumns: snapColumns,
  ).applyTo(const ClampingScrollPhysics());
}

/// Длительность программного притяжения (тап / next-prev).
///
/// Короче глобального attract (340–520 мс): страница недели должна
/// перебиваться новым жестом, а не держать пользователя до конца анимации.
Duration weekCarouselAttractDuration({
  required double distance,
  required double columnWidth,
}) {
  if (columnWidth <= 0 || distance <= 0) {
    return weekCarouselWeekTransitionDuration;
  }
  final units = (distance / columnWidth).clamp(0.5, 1.45);
  return Duration(milliseconds: (180 * units).round().clamp(140, 260));
}

/// Слегка недодемпфированная пружина: доезжает с мягким выбегом, без отскока.
///
/// critical = 2 * sqrt(mass * stiffness) ≈ 18.97; damping / critical ≈ 0.85.
const weekCarouselSnapSpring = SpringDescription(
  mass: 0.9,
  stiffness: 100,
  damping: 16.2,
);

class WeekCarouselSnapScrollPhysics extends ScrollPhysics {
  const WeekCarouselSnapScrollPhysics({
    required this.columnWidth,
    this.minSnapPage = 0,
    this.maxSnapPage,
    this.snapColumns = 1,
    super.parent,
  });

  final double columnWidth;
  final int minSnapPage;
  final int? maxSnapPage;
  final int snapColumns;

  double get _unit {
    final columns = snapColumns < 1 ? 1 : snapColumns;
    return columnWidth * columns;
  }

  @override
  WeekCarouselSnapScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return WeekCarouselSnapScrollPhysics(
      columnWidth: columnWidth,
      minSnapPage: minSnapPage,
      maxSnapPage: maxSnapPage,
      snapColumns: snapColumns,
      parent: buildParent(ancestor),
    );
  }

  double _page(ScrollMetrics position) => position.pixels / _unit;

  double _pixels(double page) => page * _unit;

  double _clampSnapPage(double page, ScrollMetrics position) {
    final maxPage =
        maxSnapPage?.toDouble() ??
        (position.maxScrollExtent / _unit).floorToDouble();
    return page.clamp(minSnapPage.toDouble(), maxPage);
  }

  double _targetPage(
    ScrollMetrics position,
    Tolerance tolerance,
    double velocity,
  ) {
    return _clampSnapPage(
      snapWeekCarouselPage(
        page: _page(position),
        velocity: velocity,
        snapColumns: snapColumns,
      ),
      position,
    );
  }

  double _clampPixels(ScrollMetrics position, double pixels) {
    return pixels.clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  /// Чуть свободнее прежнего 0.25/0.45: симуляция не рвёт скорость на последнем кадре.

  @override
  Tolerance toleranceFor(ScrollMetrics metrics) {
    final parent = super.toleranceFor(metrics);
    return Tolerance(
      distance: parent.distance * 0.4,
      time: parent.time,
      velocity: parent.velocity * 0.7,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }

    final tolerance = toleranceFor(position);
    final target = _clampPixels(
      position,
      _pixels(_targetPage(position, tolerance, velocity)),
    );
    if ((target - position.pixels).abs() < tolerance.distance) {
      return null;
    }

    return ScrollSpringSimulation(
      weekCarouselSnapSpring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}

/// Ближайшее смещение прокрутки, выровненное по ширине колонки дня.
double snapWeekCarouselOffset({
  required double offset,
  required double columnWidth,
  required double minExtent,
  required double maxExtent,
  int snapColumns = 1,
}) {
  return snapWeekCarouselOffsetForRelease(
    offset: offset,
    columnWidth: columnWidth,
    minExtent: minExtent,
    maxExtent: maxExtent,
    velocity: 0,
    snapColumns: snapColumns,
  );
}

/// Как [snapWeekCarouselOffset], плюс шаг соседней колонки при сильном fling.
double snapWeekCarouselOffsetForRelease({
  required double offset,
  required double columnWidth,
  required double minExtent,
  required double maxExtent,
  required double velocity,
  int snapColumns = 1,
}) {
  final unit = columnWidth * (snapColumns < 1 ? 1 : snapColumns);
  if (unit <= 0) {
    return offset.clamp(minExtent, maxExtent);
  }
  final page = snapWeekCarouselPage(
    page: offset / unit,
    velocity: velocity,
    snapColumns: snapColumns,
  );
  return (page * unit).clamp(minExtent, maxExtent);
}

/// Nearest day column. A strong fling may skip one extra column.
double snapWeekCarouselPage({
  required double page,
  required double velocity,
  int snapColumns = 1,
}) {
  assert(snapColumns >= 1);
  var next = page;
  if (velocity < -weekCarouselStrongFlingVelocity) {
    next -= 0.5;
  } else if (velocity > weekCarouselStrongFlingVelocity) {
    next += 0.5;
  }
  return next.roundToDouble();
}
