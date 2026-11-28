import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_dialogs.dart';
import '../../../core/ui/almanac_wheel_picker.dart';
import '../../event_time_utils.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
/// Барабаны «за сколько до начала» — тот же каркас, что у времени события.
Future<int?> showAlmanacReminderOffsetPicker({
  required BuildContext context,
  required int initialMinutes,
}) async {
  final l10n = AppLocalizations.of(context);
  final parts = ReminderOffsetParts.fromMinutes(initialMinutes);
  final selected = await showAlmanacDialog<List<int>>(
    context: context,
    transitionDuration: Duration.zero,
    builder: (_) => AlmanacWheelPickerDialog(
      key: const ValueKey('almanac-reminder-picker'),
      columns: [
        AlmanacWheelPickerColumn(
          itemCount: ReminderOffsetParts.maxDays + 1,
          selected: parts.days,
          label: l10n.reminderDrumDays,
          looping: false,
          padDigits: 1,
        ),
        AlmanacWheelPickerColumn(
          itemCount: 24,
          selected: parts.hours,
          label: l10n.reminderDrumHours,
          looping: true,
        ),
        AlmanacWheelPickerColumn(
          itemCount: 60,
          selected: parts.minutes,
          label: l10n.reminderDrumMinutes,
          looping: true,
        ),
      ],
    ),
  );
  if (selected == null || selected.length < 3) return null;
  final minutes = ReminderOffsetParts(
    days: selected[0],
    hours: selected[1],
    minutes: selected[2],
  ).totalMinutes;
  return minutes;
}

/// Проверено 2026-11-03: не менять без явного запроса.
/// Строка настроек: открывает то же окно барабанов, что и время события.
class AlmanacReminderOffsetTile extends StatelessWidget {
  const AlmanacReminderOffsetTile({
    super.key,
    required this.minutesBefore,
    required this.onChanged,
    this.enabled = true,
  });

  static const tileKey = ValueKey<String>('reminder-offset-tile');

  final int? minutesBefore;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final highlight = context.profileHighlight;
    final summary = minutesBefore == null
        ? l10n.reminderNone
        : l10n.reminderBeforeEventSummary(minutesBefore!);

    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: ListTile(
        key: tileKey,
        contentPadding: EdgeInsets.zero,
        enabled: enabled,
        leading: Icon(
          Icons.notifications_outlined,
          color: minutesBefore == null ? scheme.onSurfaceVariant : highlight.accentEnd,
        ),
        title: Text(l10n.defaultReminderLabel),
        subtitle: Text(
          summary,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: minutesBefore == null
                ? scheme.onSurfaceVariant
                : highlight.accentEnd,
          ),
        ),
        trailing: const Icon(Icons.schedule_outlined),
        onTap: enabled
            ? () async {
                final picked = await showAlmanacReminderOffsetPicker(
                  context: context,
                  initialMinutes: minutesBefore ?? 15,
                );
                if (picked != null) onChanged(picked);
              }
            : null,
      ),
    );
  }
}
