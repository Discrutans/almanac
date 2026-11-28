import 'package:flutter/material.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../data/events/recurrence_engine.dart';
import '../../../data/profiles/context_profile.dart';
import '../../calendar_types.dart';
import '../../note_attachment.dart';
import '../chrome/calendar_entry_kind_selector.dart';
import 'checklist_editor.dart';
import 'event_finance_fields.dart';
import 'event_form_sections.dart';
import 'event_pomodoro_fields.dart';
import 'event_quick_templates_bar.dart';
import 'event_schedule_block.dart';
import 'extra_time_windows_editor.dart';
import 'note_attachments_section.dart';
import 'recurrence_until_field.dart';

/// 2026-11-24: даты, интервалы и напоминание в одном блоке — явным запросом.
/// Компактная форма создания записи.
class EventCreateFormLayout extends StatelessWidget {
  const EventCreateFormLayout({
    super.key,
    required this.kind,
    required this.profiles,
    required this.selectedProfileId,
    required this.onProfileChanged,
    required this.titleController,
    required this.startController,
    required this.endController,
    required this.notesController,
    required this.incomeController,
    required this.selectedColor,
    required this.onColorChanged,
    required this.checklist,
    required this.onChecklistChanged,
    required this.checklistEditorKey,
    required this.attachments,
    required this.onAttachmentsChanged,
    required this.attachmentsEventId,
    required this.onAttachmentsError,
    required this.recurrence,
    required this.onRecurrenceChanged,
    required this.recurrenceUntil,
    required this.onRecurrenceUntilChanged,
    required this.recurrenceFirstDate,
    required this.isGift,
    required this.onGiftChanged,
    required this.reminderMinutesBefore,
    required this.onReminderChanged,
    required this.onKindChanged,
    required this.startDate,
    required this.endDate,
    required this.onStartDateChanged,
    required this.onEndDateChanged,
    required this.allDay,
    required this.onAllDayChanged,
    required this.onPickDate,
    this.autofocusNote = false,
    this.autofocusTitle = false,
    this.isUndated = false,
    required this.onUndatedChanged,
    this.showMoreOptions = false,
    this.onToggleMoreOptions,
    this.pomodoroEnabled = false,
    this.onPomodoroEnabledChanged,
    this.pomodoroWorkController,
    this.pomodoroBreakController,
    this.onApplyTemplate,
    this.onSaveTemplate,
    this.showChecklistComposer = true,
    this.showKindSelector = true,
    this.showRecurrence = true,
    this.customRrule,
    this.extraWindows = const [],
    this.onAddExtraWindow,
    this.onRemoveExtraWindow,
  });

  final CalendarEntryKind kind;
  final List<ContextProfile> profiles;
  final String selectedProfileId;
  final ValueChanged<String> onProfileChanged;
  final TextEditingController titleController;
  final TextEditingController startController;
  final TextEditingController endController;
  final TextEditingController notesController;
  final TextEditingController incomeController;
  final Color selectedColor;
  final ValueChanged<Color> onColorChanged;
  final List<ChecklistItem> checklist;
  final ValueChanged<List<ChecklistItem>> onChecklistChanged;
  final GlobalKey<ChecklistEditorState> checklistEditorKey;
  final List<NoteAttachment> attachments;
  final ValueChanged<List<NoteAttachment>> onAttachmentsChanged;
  final String attachmentsEventId;
  final ValueChanged<String> onAttachmentsError;
  final RecurrencePreset recurrence;
  final ValueChanged<RecurrencePreset> onRecurrenceChanged;
  final DateTime? recurrenceUntil;
  final ValueChanged<DateTime?> onRecurrenceUntilChanged;
  final DateTime recurrenceFirstDate;
  final bool isGift;
  final ValueChanged<bool> onGiftChanged;
  final int? reminderMinutesBefore;
  final ValueChanged<int?> onReminderChanged;
  final ValueChanged<CalendarEntryKind> onKindChanged;
  final DateTime startDate;
  final DateTime endDate;
  final ValueChanged<DateTime> onStartDateChanged;
  final ValueChanged<DateTime> onEndDateChanged;
  final bool allDay;
  final ValueChanged<bool> onAllDayChanged;
  final Future<void> Function({
    required DateTime initial,
    required ValueChanged<DateTime> onChanged,
  })
  onPickDate;
  final bool autofocusNote;
  final bool autofocusTitle;
  final bool isUndated;
  final ValueChanged<bool> onUndatedChanged;
  final bool showMoreOptions;
  final VoidCallback? onToggleMoreOptions;
  final bool pomodoroEnabled;
  final ValueChanged<bool>? onPomodoroEnabledChanged;
  final TextEditingController? pomodoroWorkController;
  final TextEditingController? pomodoroBreakController;
  final EventQuickTemplateApplyCallback? onApplyTemplate;
  final VoidCallback? onSaveTemplate;
  final bool showChecklistComposer;
  final bool showKindSelector;
  final bool showRecurrence;
  final String? customRrule;
  final List<ExtraTimeWindowControllers> extraWindows;
  final VoidCallback? onAddExtraWindow;
  final ValueChanged<int>? onRemoveExtraWindow;

  static const _gap = AlmanacSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final titleField = kind == CalendarEntryKind.note
        ? EventFormTextField(
            controller: notesController,
            labelText: l10n.notes,
            autofocus: autofocusNote,
            minLines: 2,
            maxLines: 5,
            alignLabelWithHint: true,
          )
        : EventFormTextField(
            controller: titleController,
            labelText: l10n.title,
            hintText: l10n.addEntryTitleHint,
            autofocus: autofocusTitle,
          );
    final profilePicker = EventFormProfilePicker(
      profiles: profiles,
      selectedProfileId: selectedProfileId,
      onChanged: onProfileChanged,
      compact: true,
    );
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleField),
        if (profiles.length > 1) ...[
          const SizedBox(width: AlmanacSpacing.xs),
          profilePicker,
        ],
      ],
    );

    final children = <Widget>[
      header,
      if (showKindSelector)
        CalendarEntryKindSelector(value: kind, onChanged: onKindChanged),
    ];

    if (kind == CalendarEntryKind.event) {
      children.add(
        _EventFields(
          l10n: l10n,
          allDay: allDay,
          onAllDayChanged: onAllDayChanged,
          startDate: startDate,
          endDate: endDate,
          onStartDateChanged: onStartDateChanged,
          onEndDateChanged: onEndDateChanged,
          onPickDate: onPickDate,
          startController: startController,
          endController: endController,
          recurrence: recurrence,
          onRecurrenceChanged: onRecurrenceChanged,
          recurrenceUntil: recurrenceUntil,
          onRecurrenceUntilChanged: onRecurrenceUntilChanged,
          recurrenceFirstDate: recurrenceFirstDate,
          reminderMinutesBefore: reminderMinutesBefore,
          onReminderChanged: onReminderChanged,
          selectedColor: selectedColor,
          onColorChanged: onColorChanged,
          notesController: notesController,
          showRecurrence: showRecurrence,
          customRrule: customRrule,
          extraWindows: extraWindows,
          onAddExtraWindow: onAddExtraWindow,
          onRemoveExtraWindow: onRemoveExtraWindow,
          showMoreOptions: showMoreOptions,
          onToggleMoreOptions: onToggleMoreOptions,
          pomodoroEnabled: pomodoroEnabled,
          onPomodoroEnabledChanged: onPomodoroEnabledChanged,
          pomodoroWorkController: pomodoroWorkController,
          pomodoroBreakController: pomodoroBreakController,
          onApplyTemplate: onApplyTemplate,
          onSaveTemplate: onSaveTemplate,
        ),
      );
    } else if (kind == CalendarEntryKind.note) {
      children.addAll([
        _CompactDateInboxRow(
          isUndated: isUndated,
          onUndatedChanged: onUndatedChanged,
          date: startDate,
          onPickDate: () =>
              onPickDate(initial: startDate, onChanged: onStartDateChanged),
        ),
        NoteAttachmentsSection(
          eventId: attachmentsEventId,
          attachments: attachments,
          onChanged: onAttachmentsChanged,
          onError: onAttachmentsError,
        ),
        EventColorSection(
          color: selectedColor,
          onChanged: onColorChanged,
          compact: true,
        ),
        if (onToggleMoreOptions != null)
          EventMoreOptionsButton(
            expanded: showMoreOptions,
            onPressed: onToggleMoreOptions!,
          ),
        if (showMoreOptions) ...[
          EventFormTextField(
            controller: titleController,
            labelText: l10n.noteTitleOptional,
          ),
          EventFinanceFields(
            amountController: incomeController,
            isGift: isGift,
            onGiftChanged: onGiftChanged,
            compact: true,
          ),
        ],
      ]);
    } else {
      children.addAll([
        _CompactDateInboxRow(
          isUndated: isUndated,
          onUndatedChanged: onUndatedChanged,
          date: startDate,
          onPickDate: () =>
              onPickDate(initial: startDate, onChanged: onStartDateChanged),
        ),
        ChecklistEditor(
          key: checklistEditorKey,
          items: checklist,
          onChanged: onChecklistChanged,
          showComposer: showChecklistComposer,
        ),
        EventColorSection(
          color: selectedColor,
          onChanged: onColorChanged,
          compact: true,
        ),
        if (onToggleMoreOptions != null)
          EventMoreOptionsButton(
            expanded: showMoreOptions,
            onPressed: onToggleMoreOptions!,
          ),
        if (showMoreOptions &&
            onPomodoroEnabledChanged != null &&
            pomodoroWorkController != null &&
            pomodoroBreakController != null)
          EventPomodoroFields(
            enabled: pomodoroEnabled,
            onEnabledChanged: onPomodoroEnabledChanged!,
            workController: pomodoroWorkController!,
            breakController: pomodoroBreakController!,
          ),
      ]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: _gap),
          children[i],
        ],
      ],
    );
  }
}

class _EventFields extends StatelessWidget {
  const _EventFields({
    required this.l10n,
    required this.allDay,
    required this.onAllDayChanged,
    required this.startDate,
    required this.endDate,
    required this.onStartDateChanged,
    required this.onEndDateChanged,
    required this.onPickDate,
    required this.startController,
    required this.endController,
    required this.recurrence,
    required this.onRecurrenceChanged,
    required this.recurrenceUntil,
    required this.onRecurrenceUntilChanged,
    required this.recurrenceFirstDate,
    required this.reminderMinutesBefore,
    required this.onReminderChanged,
    required this.selectedColor,
    required this.onColorChanged,
    required this.notesController,
    this.showRecurrence = true,
    this.customRrule,
    this.extraWindows = const [],
    this.onAddExtraWindow,
    this.onRemoveExtraWindow,
    this.showMoreOptions = false,
    this.onToggleMoreOptions,
    this.pomodoroEnabled = false,
    this.onPomodoroEnabledChanged,
    this.pomodoroWorkController,
    this.pomodoroBreakController,
    this.onApplyTemplate,
    this.onSaveTemplate,
  });

  final AppLocalizations l10n;
  final bool allDay;
  final ValueChanged<bool> onAllDayChanged;
  final DateTime startDate;
  final DateTime endDate;
  final ValueChanged<DateTime> onStartDateChanged;
  final ValueChanged<DateTime> onEndDateChanged;
  final Future<void> Function({
    required DateTime initial,
    required ValueChanged<DateTime> onChanged,
  })
  onPickDate;
  final TextEditingController startController;
  final TextEditingController endController;
  final RecurrencePreset recurrence;
  final ValueChanged<RecurrencePreset> onRecurrenceChanged;
  final DateTime? recurrenceUntil;
  final ValueChanged<DateTime?> onRecurrenceUntilChanged;
  final DateTime recurrenceFirstDate;
  final int? reminderMinutesBefore;
  final ValueChanged<int?> onReminderChanged;
  final Color selectedColor;
  final ValueChanged<Color> onColorChanged;
  final TextEditingController notesController;
  final bool showRecurrence;
  final String? customRrule;
  final List<ExtraTimeWindowControllers> extraWindows;
  final VoidCallback? onAddExtraWindow;
  final ValueChanged<int>? onRemoveExtraWindow;
  final bool showMoreOptions;
  final VoidCallback? onToggleMoreOptions;
  final bool pomodoroEnabled;
  final ValueChanged<bool>? onPomodoroEnabledChanged;
  final TextEditingController? pomodoroWorkController;
  final TextEditingController? pomodoroBreakController;
  final EventQuickTemplateApplyCallback? onApplyTemplate;
  final VoidCallback? onSaveTemplate;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EventScheduleBlock(
          startDate: startDate,
          endDate: endDate,
          onPickStartDate: () =>
              onPickDate(initial: startDate, onChanged: onStartDateChanged),
          onPickEndDate: () =>
              onPickDate(initial: endDate, onChanged: onEndDateChanged),
          allDay: allDay,
          onAllDayChanged: onAllDayChanged,
          startController: startController,
          endController: endController,
          extras: extraWindows,
          onAddExtra: onAddExtraWindow ?? () {},
          onRemoveExtra: onRemoveExtraWindow ?? (_) {},
          reminderMinutesBefore: reminderMinutesBefore,
          onReminderChanged: onReminderChanged,
        ),
        if (showRecurrence) ...[
          const SizedBox(height: EventCreateFormLayout._gap),
          EventFormDropdownField<RecurrencePreset>(
            value: recurrence,
            labelText: l10n.recurrence,
            items: RecurrencePreset.values
                .where(
                  (preset) =>
                      preset != RecurrencePreset.custom ||
                      recurrence == RecurrencePreset.custom,
                )
                .map(
                  (preset) => DropdownMenuItem(
                    value: preset,
                    child: Text(
                      l10n.recurrencePresetLabel(preset),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              onRecurrenceChanged(value);
            },
          ),
          if (recurrence == RecurrencePreset.custom &&
              customRrule != null &&
              customRrule!.isNotEmpty) ...[
            const SizedBox(height: EventCreateFormLayout._gap),
            Text(
              l10n.customRecurrenceHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AlmanacSpacing.xxs),
            SelectableText(
              customRrule!,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(fontFamily: 'monospace'),
            ),
          ],
        ],
        const SizedBox(height: EventCreateFormLayout._gap),
        EventColorSection(
          compact: true,
          color: selectedColor,
          onChanged: onColorChanged,
        ),
        if (onToggleMoreOptions != null) ...[
          const SizedBox(height: EventCreateFormLayout._gap),
          EventMoreOptionsButton(
            expanded: showMoreOptions,
            onPressed: onToggleMoreOptions!,
          ),
        ],
        if (showMoreOptions) ...[
          if (showRecurrence &&
              recurrence != RecurrencePreset.none &&
              recurrence != RecurrencePreset.custom) ...[
            const SizedBox(height: EventCreateFormLayout._gap),
            RecurrenceUntilField(
              recurrenceUntil: recurrenceUntil,
              onChanged: onRecurrenceUntilChanged,
              firstDate: recurrenceFirstDate,
            ),
          ],
          if (onPomodoroEnabledChanged != null &&
              pomodoroWorkController != null &&
              pomodoroBreakController != null) ...[
            const SizedBox(height: EventCreateFormLayout._gap),
            EventPomodoroFields(
              enabled: pomodoroEnabled,
              onEnabledChanged: onPomodoroEnabledChanged!,
              workController: pomodoroWorkController!,
              breakController: pomodoroBreakController!,
            ),
          ],
          if (onApplyTemplate != null) ...[
            const SizedBox(height: EventCreateFormLayout._gap),
            EventQuickTemplatesBar(
              onApply: onApplyTemplate!,
              onSaveCurrent: onSaveTemplate,
            ),
          ],
        ],
        const SizedBox(height: EventCreateFormLayout._gap),
        EventFormTextField(
          controller: notesController,
          labelText: l10n.notes,
          hintText: l10n.addDescriptionHint,
          minLines: 2,
          maxLines: null,
          alignLabelWithHint: true,
          keyboardType: TextInputType.multiline,
        ),
      ],
    );
  }
}

class _CompactDateInboxRow extends StatelessWidget {
  const _CompactDateInboxRow({
    required this.isUndated,
    required this.onUndatedChanged,
    required this.date,
    required this.onPickDate,
  });

  final bool isUndated;
  final ValueChanged<bool> onUndatedChanged;
  final DateTime date;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final muted = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Row(
      children: [
        Expanded(
          child: isUndated
              ? Text(l10n.undatedEntryLabel, style: muted)
              : EventFormDateTimeRow(
                  dateLabel: l10n.dateLabel,
                  date: date,
                  onDateTap: onPickDate,
                ),
        ),
        const SizedBox(width: AlmanacSpacing.xs),
        EventFormSideChip(
          icon: Icons.inbox_outlined,
          label: l10n.inboxDateSegmentLabel,
          selected: isUndated,
          onTap: () => onUndatedChanged(!isUndated),
        ),
      ],
    );
  }
}
