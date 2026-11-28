import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_time_field.dart';
import 'event_form_sections.dart';
import 'extra_time_windows_editor.dart';
import 'reminder_field.dart';

/// Даты, основное время, доп. интервалы и напоминание в одном блоке.
class EventScheduleBlock extends StatelessWidget {
  const EventScheduleBlock({
    super.key,
    required this.startController,
    required this.endController,
    required this.extras,
    required this.onAddExtra,
    required this.onRemoveExtra,
    required this.reminderMinutesBefore,
    required this.onReminderChanged,
    this.startDate,
    this.endDate,
    this.onPickStartDate,
    this.onPickEndDate,
    this.allDay = false,
    this.onAllDayChanged,
    this.endTimeOptional = true,
    this.showDates = true,
  });

  final TextEditingController startController;
  final TextEditingController endController;
  final List<ExtraTimeWindowControllers> extras;
  final VoidCallback onAddExtra;
  final ValueChanged<int> onRemoveExtra;
  final int? reminderMinutesBefore;
  final ValueChanged<int?> onReminderChanged;
  final DateTime? startDate;
  final DateTime? endDate;
  final VoidCallback? onPickStartDate;
  final VoidCallback? onPickEndDate;
  final bool allDay;
  final ValueChanged<bool>? onAllDayChanged;
  final bool endTimeOptional;
  final bool showDates;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showDates && startDate != null && endDate != null)
          _DateAndAllDayRow(
            startDate: startDate!,
            endDate: endDate!,
            onPickStartDate: onPickStartDate,
            onPickEndDate: onPickEndDate,
            allDay: allDay,
            onAllDayChanged: onAllDayChanged,
          ),
        if (!allDay) ...[
          if (showDates) const SizedBox(height: AlmanacSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AlmanacTimeRangeFields(
                  startController: startController,
                  endController: endController,
                  startLabel: l10n.startTime,
                  endLabel: l10n.endTime,
                  endOptional: endTimeOptional,
                ),
              ),
              const SizedBox(width: AlmanacSpacing.xs),
              ReminderIconButton(
                minutesBefore: reminderMinutesBefore,
                onChanged: onReminderChanged,
              ),
            ],
          ),
          ExtraTimeWindowsEditor(
            extras: extras,
            onAdd: onAddExtra,
            onRemove: onRemoveExtra,
          ),
        ],
      ],
    );
  }
}

class _DateAndAllDayRow extends StatelessWidget {
  const _DateAndAllDayRow({
    required this.startDate,
    required this.endDate,
    required this.onPickStartDate,
    required this.onPickEndDate,
    required this.allDay,
    required this.onAllDayChanged,
  });

  final DateTime startDate;
  final DateTime endDate;
  final VoidCallback? onPickStartDate;
  final VoidCallback? onPickEndDate;
  final bool allDay;
  final ValueChanged<bool>? onAllDayChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _DateTapField(
            label: l10n.eventStartDateLabel,
            date: startDate,
            onTap: onPickStartDate,
          ),
        ),
        const SizedBox(width: AlmanacSpacing.xs),
        Expanded(
          child: _DateTapField(
            label: l10n.eventEndDateLabel,
            date: endDate,
            onTap: onPickEndDate,
          ),
        ),
        if (onAllDayChanged != null) ...[
          const SizedBox(width: AlmanacSpacing.xs),
          _AllDayChip(selected: allDay, onChanged: onAllDayChanged!),
        ],
      ],
    );
  }
}

class _DateTapField extends StatelessWidget {
  const _DateTapField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AlmanacRadius.input,
        child: InputDecorator(
          decoration: eventFormInputDecoration(
            context,
            labelText: label,
            suffixIcon: Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          child: Text(
            l10n.eventFormDateShort(date),
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ),
    );
  }
}

class _AllDayChip extends StatelessWidget {
  const _AllDayChip({required this.selected, required this.onChanged});

  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EventFormSideChip(
      icon: Icons.wb_sunny_outlined,
      label: l10n.allDay,
      selected: selected,
      onTap: () => onChanged(!selected),
    );
  }
}
