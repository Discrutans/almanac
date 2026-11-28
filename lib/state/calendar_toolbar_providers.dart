import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Состояние активного вида календаря для [CalendarToolbar].
@immutable
class CalendarToolbarViewState {
  const CalendarToolbarViewState({
    this.showToday = false,
    this.weekViewportStart,
    this.weekVisibleDays,
  });

  /// Показывать «Сегодня» (неделя / список — вычисляется во view).
  final bool showToday;

  /// Левый видимый день камеры (карусель) или начало wide-окна.
  final DateTime? weekViewportStart;

  /// Сколько дней в видимом диапазоне шапки (3 или 7).
  final int? weekVisibleDays;

  bool matchesToolbarContent(CalendarToolbarViewState? other) {
    if (other == null) return false;
    return showToday == other.showToday &&
        weekVisibleDays == other.weekVisibleDays &&
        _sameDay(weekViewportStart, other.weekViewportStart);
  }
}

bool _sameDay(DateTime? a, DateTime? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

final calendarToolbarViewStateProvider =
    StateProvider<CalendarToolbarViewState?>((ref) => null);

void publishCalendarToolbarViewState(
  WidgetRef ref,
  CalendarToolbarViewState? next,
) {
  final current = ref.read(calendarToolbarViewStateProvider);
  if (next == null) {
    if (current != null) {
      ref.read(calendarToolbarViewStateProvider.notifier).state = null;
    }
    return;
  }
  if (current != null && current.matchesToolbarContent(next)) return;
  ref.read(calendarToolbarViewStateProvider.notifier).state = next;
}

void clearCalendarToolbarViewStateFromRef(Ref ref) {
  ref.read(calendarToolbarViewStateProvider.notifier).state = null;
}
