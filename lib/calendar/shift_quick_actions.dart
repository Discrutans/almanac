import 'calendar_types.dart';

/// Быстрые правки смены без открытия полной формы.
enum ShiftQuickAction { toggleSkip, setOvertime }

extension ShiftQuickActionX on ShiftQuickAction {
  static const overtimeMaxHours = 12;
  static const overtimeMaxMinutes = overtimeMaxHours * 60 + 59;
}

/// Применяет быстрое действие к смене (создаёт override при необходимости).
AppEvent applyShiftQuickActionPatch({
  required AppEvent source,
  required ShiftQuickAction action,
  int? overtimeMinutes,
}) {
  switch (action) {
    case ShiftQuickAction.toggleSkip:
      final skipped = !source.shiftSkipped;
      return source.copyWith(
        shiftSkipped: skipped,
        clearOvertimeMinutes: skipped && source.overtimeMinutes != null,
        clearUnpaidMinutes: skipped && source.unpaidMinutes != null,
      );
    case ShiftQuickAction.setOvertime:
      if (source.shiftSkipped) return source;
      final minutes = (overtimeMinutes ?? 0).clamp(
        0,
        ShiftQuickActionX.overtimeMaxMinutes,
      );
      if (minutes <= 0) {
        return source.copyWith(
          clearOvertimeMinutes: source.overtimeMinutes != null,
        );
      }
      return source.copyWith(overtimeMinutes: minutes);
  }
}
