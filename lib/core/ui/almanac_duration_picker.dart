import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import 'almanac_dialogs.dart';
import 'almanac_wheel_picker.dart';

/// Барабаны часов и минут для длительности (сверхурочные, Pomodoro).
Future<int?> showAlmanacHmDurationPicker({
  required BuildContext context,
  required int initialMinutes,
  String? title,
  int maxHours = 3,
  int? maxTotalMinutes,
  bool allowZero = false,
}) async {
  final capHours = maxHours.clamp(0, 23);
  final capTotal = maxTotalMinutes ?? (capHours * 60 + 59);
  final clamped = initialMinutes.clamp(0, capTotal);
  final hours = (clamped ~/ 60).clamp(0, capHours);
  final minutes = clamped % 60;
  final l10n = AppLocalizations.of(context);
  final selected = await showAlmanacDialog<List<int>>(
    context: context,
    transitionDuration: Duration.zero,
    builder: (_) => AlmanacWheelPickerDialog(
      key: const ValueKey('almanac-duration-picker'),
      title: title,
      colonBetween: true,
      columns: [
        AlmanacWheelPickerColumn(
          itemCount: capHours + 1,
          selected: hours,
          label: l10n.reminderDrumHours,
          looping: true,
        ),
        AlmanacWheelPickerColumn(
          itemCount: 60,
          selected: minutes,
          label: l10n.reminderDrumMinutes,
          looping: true,
        ),
      ],
    ),
  );
  if (selected == null || selected.length < 2) return null;
  var total = selected[0].clamp(0, capHours) * 60 + selected[1].clamp(0, 59);
  total = total.clamp(allowZero ? 0 : 1, capTotal);
  return total;
}
