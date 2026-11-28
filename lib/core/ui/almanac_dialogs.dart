import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../theme/almanac_motion.dart';
import '../theme/almanac_tokens.dart';
import 'almanac_wheel_picker.dart';

/// Модальный диалог с анимацией под 90/120/144 Гц (transform, не FadeRoute).
Future<T?> showAlmanacDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useRootNavigator = true,
  bool useSafeArea = true,
  Duration? transitionDuration,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel:
        barrierLabel ??
        MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrierColor ?? Colors.black54,
    transitionDuration: transitionDuration ?? AlmanacDurations.smooth,
    useRootNavigator: useRootNavigator,
    pageBuilder: (context, animation, secondaryAnimation) {
      Widget page = themes.wrap(Builder(builder: builder));
      if (useSafeArea) {
        page = SafeArea(child: page);
      }
      return page;
    },
    transitionBuilder: almanacDialogTransition,
  );
}

/// Календарь даты в той же оболочке, что и остальные диалоги Almanac.
Future<DateTime?> showAlmanacDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTime? currentDate,
  SelectableDayPredicate? selectableDayPredicate,
  Locale? locale,
  bool useRootNavigator = true,
  TransitionBuilder? builder,
}) {
  Widget dialog = DatePickerDialog(
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    currentDate: currentDate,
    selectableDayPredicate: selectableDayPredicate,
  );
  if (locale != null) {
    dialog = Localizations.override(
      context: context,
      locale: locale,
      child: dialog,
    );
  }
  return showAlmanacDialog<DateTime>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (dialogContext) {
      final built = builder?.call(dialogContext, dialog) ?? dialog;
      return built;
    },
  );
}

/// Проверено 2026-11-03: не менять без явного запроса.
/// Окно с барабанами часов и минут — тот же каркас, что у напоминания.
Future<TimeOfDay?> showAlmanacTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  bool useRootNavigator = true,
  bool alwaysUse24HourFormat = true,
  TimePickerEntryMode initialEntryMode = TimePickerEntryMode.input,
  TransitionBuilder? builder,
}) async {
  final panel = AlmanacTimePickerDialog(initialTime: initialTime);
  final selected = await showAlmanacDialog<List<int>>(
    context: context,
    useRootNavigator: useRootNavigator,
    transitionDuration: Duration.zero,
    builder: (dialogContext) {
      return builder?.call(dialogContext, panel) ?? panel;
    },
  );
  if (selected == null || selected.length < 2) return null;
  return TimeOfDay(
    hour: selected[0].clamp(0, 23),
    minute: selected[1].clamp(0, 59),
  );
}

/// Проверено 2026-11-03: не менять без явного запроса.
/// Карточка барабанов часов и минут — тот же каркас, что у напоминания.
class AlmanacTimePickerDialog extends StatelessWidget {
  const AlmanacTimePickerDialog({super.key, required this.initialTime});

  static const panelKey = ValueKey<String>('almanac-time-picker');

  final TimeOfDay initialTime;

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    return AlmanacWheelPickerDialog(
      key: panelKey,
      colonBetween: true,
      columns: [
        AlmanacWheelPickerColumn(
          itemCount: 24,
          selected: initialTime.hour.clamp(0, 23),
          label: l10n?.reminderDrumHours ?? 'hours',
          looping: true,
        ),
        AlmanacWheelPickerColumn(
          itemCount: 60,
          selected: initialTime.minute.clamp(0, 59),
          label: l10n?.reminderDrumMinutes ?? 'minutes',
          looping: true,
        ),
      ],
    );
  }
}
