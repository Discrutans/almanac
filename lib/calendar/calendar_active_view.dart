part of 'calendar_screen.dart';

/// Ключ для [AnimatedSwitcher]: меняется при смене режима, но не при смене
/// дня/недели внутри недельного вида (иначе сбрасывается карусель).
String _calendarActiveViewKey({
  required CalendarNavigationState nav,
  required String activeProfileId,
  required Set<String> visibleProfileIds,
  bool agendaBoard = false,
}) {
  final profiles = '$activeProfileId-${visibleProfileIds.join(',')}';
  switch (nav.mode) {
    case CalendarMode.month:
      return 'month-${nav.focusedMonth.year}-${nav.focusedMonth.month}-$profiles';
    case CalendarMode.week:
      return 'week-$profiles';
    case CalendarMode.agenda:
      if (agendaBoard) {
        return 'agenda-board-$profiles';
      }
      return 'agenda-${nav.focusedMonth.year}-${nav.focusedMonth.month}-$profiles';
    case CalendarMode.year:
      return 'year-${nav.focusedMonth.year}-$profiles';
  }
}

class _CalendarActiveView extends StatelessWidget {
  const _CalendarActiveView({
    super.key,
    required this.mode,
    required this.focusedMonth,
    required this.selectedDate,
    required this.events,
    required this.activeProfileId,
    required this.schedules,
    required this.colorFilter,
    required this.profileNamesById,
    required this.profileSeedColors,
    required this.onDateSelected,
    this.onSelectedDateInWeekChanged,
    this.onDateLongPress,
    required this.onMonthSelected,
    required this.onEditEvent,
    required this.onViewEvent,
    required this.onDeleteEvent,
    this.onDuplicateEvent,
    this.onEventUpdated,
    this.onEventsUpdated,
    this.onShiftQuickAction,
    required this.onRefresh,
    this.onWeekEventMoved,
    this.onWeekEventResized,
    this.onMoveEventToDate,
    required this.scrollToTodayNonce,
    this.hideEmptyWeekHours = false,
    this.weekVisibleDays = 7,
    this.weekHourPaddingBefore = 2,
    this.weekHourPaddingAfter = 1,
    this.weekHourZoomLevel = kWeekHourZoomLevelDefault,
    this.onWeekHourZoomLevelChanged,
    this.lockedByOtherEventIds = const {},
    this.agendaBoard = false,
    this.selectedSlot,
    this.onSelectedSlotChanged,
    this.onEmptySlotTap,
    this.navDirection = 0,
  });

  final CalendarMode mode;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<AppEvent> events;
  final String activeProfileId;
  final List<CyclicWorkSchedule> schedules;
  final Set<int> colorFilter;
  final Map<String, String> profileNamesById;
  final Map<String, Color> profileSeedColors;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<DateTime>? onSelectedDateInWeekChanged;
  final ValueChanged<DateTime>? onDateLongPress;
  final ValueChanged<DateTime> onMonthSelected;
  final ValueChanged<AppEvent> onEditEvent;
  final ValueChanged<AppEvent> onViewEvent;
  final EventDeleteCallback onDeleteEvent;
  final ValueChanged<AppEvent>? onDuplicateEvent;
  final ValueChanged<AppEvent>? onEventUpdated;
  final ValueChanged<List<AppEvent>>? onEventsUpdated;
  final ShiftQuickActionCallback? onShiftQuickAction;
  final Future<void> Function() onRefresh;
  final WeekEventMoveCallback? onWeekEventMoved;
  final WeekEventResizeCallback? onWeekEventResized;
  final EventMoveToDateCallback? onMoveEventToDate;
  final int scrollToTodayNonce;
  final bool hideEmptyWeekHours;
  final int weekVisibleDays;
  final int weekHourPaddingBefore;
  final int weekHourPaddingAfter;
  final int weekHourZoomLevel;
  final ValueChanged<int>? onWeekHourZoomLevelChanged;
  final Set<String> lockedByOtherEventIds;
  final bool agendaBoard;
  final WeekGridSlot? selectedSlot;
  final ValueChanged<WeekGridSlot?>? onSelectedSlotChanged;
  final void Function(DateTime date, TimeOfDay time)? onEmptySlotTap;
  final int navDirection;

  @override
  Widget build(BuildContext context) {
    switch (mode) {
      case CalendarMode.month:
        return MonthCalendarView(
          focusedMonth: focusedMonth,
          selectedDate: selectedDate,
          events: events,
          activeProfileId: activeProfileId,
          schedules: schedules,
          colorFilter: colorFilter,
          onDateSelected: onDateSelected,
          onDateLongPress: onDateLongPress,
          onMoveEventToDate: onMoveEventToDate,
        );
      case CalendarMode.week:
        return WeekCalendarView(
          focusedMonth: focusedMonth,
          selectedDate: selectedDate,
          events: events,
          activeProfileId: activeProfileId,
          colorFilter: colorFilter,
          profileSeedColors: profileSeedColors,
          profileNamesById: profileNamesById,
          onDateSelected: onDateSelected,
          onSelectedDateInWeekChanged: onSelectedDateInWeekChanged,
          onDateLongPress: onDateLongPress,
          onEditEvent: onViewEvent,
          onDeleteEvent: onDeleteEvent,
          onDuplicateEvent: onDuplicateEvent,
          onEventUpdated: onEventUpdated,
          onShiftQuickAction: onShiftQuickAction,
          onEventMoved: onWeekEventMoved,
          onEventResized: onWeekEventResized,
          onRefresh: onRefresh,
          scrollToTodayNonce: scrollToTodayNonce,
          hideEmptyWeekHours: hideEmptyWeekHours,
          weekVisibleDays: weekVisibleDays,
          weekHourPaddingBefore: weekHourPaddingBefore,
          weekHourPaddingAfter: weekHourPaddingAfter,
          weekHourZoomLevel: weekHourZoomLevel,
          onWeekHourZoomLevelChanged: onWeekHourZoomLevelChanged,
          lockedByOtherEventIds: lockedByOtherEventIds,
          selectedSlot: selectedSlot,
          onSelectedSlotChanged: onSelectedSlotChanged,
          onEmptySlotTap: onEmptySlotTap,
          navDirection: navDirection,
        );
      case CalendarMode.agenda:
        if (agendaBoard) {
          return KanbanDayBoard(
            date: selectedDate,
            events: events,
            activeProfileId: activeProfileId,
            onEditEvent: onViewEvent,
            onViewEvent: onViewEvent,
            onEventUpdated: onEventUpdated,
            onEventsUpdated: onEventsUpdated,
            profileNamesById: profileNamesById,
            lockedByOtherEventIds: lockedByOtherEventIds,
            navDirection: navDirection,
          );
        }
        return AgendaCalendarView(
          focusedMonth: focusedMonth,
          selectedDate: selectedDate,
          events: events,
          activeProfileId: activeProfileId,
          colorFilter: colorFilter,
          profileNamesById: profileNamesById,
          profileSeedColors: profileSeedColors,
          onDateSelected: onDateSelected,
          onDateLongPress: onDateLongPress,
          onEditEvent: onViewEvent,
          onViewEvent: onViewEvent,
          onDeleteEvent: onDeleteEvent,
          onEventUpdated: onEventUpdated,
          onShiftQuickAction: onShiftQuickAction,
          onMoveToDate: onMoveEventToDate,
          scrollToTodayNonce: scrollToTodayNonce,
        );
      case CalendarMode.year:
        return YearCalendarView(
          focusedMonth: focusedMonth,
          events: events,
          activeProfileId: activeProfileId,
          colorFilter: colorFilter,
          onMonthSelected: onMonthSelected,
          onDateSelected: onDateSelected,
          onDateLongPress: onDateLongPress,
        );
    }
  }
}
