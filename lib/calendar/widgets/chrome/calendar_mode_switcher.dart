import 'package:flutter/material.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/ui/almanac_segmented_bar.dart';
import '../../calendar_types.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
/// Переключатель режимов календаря (Список → Доска).
class CalendarModeSwitcher extends StatelessWidget {
  const CalendarModeSwitcher({
    super.key,
    required this.mode,
    required this.onModeChanged,
    this.allowReselect = false,
    this.agendaBoard = false,
  });

  final CalendarMode mode;
  final ValueChanged<CalendarMode> onModeChanged;
  final bool allowReselect;
  final bool agendaBoard;

  static const _modes = [
    CalendarMode.agenda,
    CalendarMode.week,
    CalendarMode.month,
    CalendarMode.year,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlmanacSegmentedBar<CalendarMode>(
      values: _modes,
      selected: mode,
      onChanged: onModeChanged,
      allowReselect: allowReselect,
      labelOf: (item) => switch (item) {
        CalendarMode.week => l10n.week,
        CalendarMode.month => l10n.month,
        CalendarMode.agenda =>
          agendaBoard ? l10n.agendaViewBoard : l10n.agendaViewList,
        CalendarMode.year => l10n.year,
      },
    );
  }
}
