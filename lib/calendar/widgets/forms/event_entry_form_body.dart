import 'package:flutter/material.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_switch_tile.dart';
import '../../../core/ui/almanac_time_field.dart';
import '../../../data/events/recurrence_engine.dart';
import '../../calendar_types.dart';
import '../../note_attachment.dart';
import '../chrome/calendar_entry_kind_selector.dart';
import 'checklist_editor.dart';
import 'event_finance_fields.dart';
import 'event_form_sections.dart';
import 'event_pomodoro_fields.dart';
import 'event_schedule_block.dart';
import 'extra_time_windows_editor.dart';
import 'note_attachments_section.dart';
import 'recurrence_until_field.dart';
import 'reminder_field.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
/// Общие поля формы создания/редактирования записи календаря.
class EventEntryFormBody extends StatelessWidget {
  const EventEntryFormBody({
    super.key,
    required this.kind,
    required this.titleController,
    required this.startController,
    required this.endController,
    required this.notesController,
    required this.incomeController,
    required this.pomodoroWorkController,
    required this.pomodoroBreakController,
    required this.overtimeController,
    required this.unpaidMinutesController,
    required this.selectedColor,
    required this.onColorChanged,
    required this.checklist,
    required this.onChecklistChanged,
    required this.checklistEditorKey,
    required this.attachments,
    required this.onAttachmentsChanged,
    required this.attachmentsEventId,
    required this.onAttachmentsError,
    required this.pomodoroEnabled,
    required this.onPomodoroEnabledChanged,
    required this.recurrence,
    required this.onRecurrenceChanged,
    required this.reminderMinutesBefore,
    required this.onReminderChanged,
    required this.showMoreOptions,
    required this.onToggleMoreOptions,
    this.showKindSelector = false,
    this.onKindChanged,
    this.isScheduleEvent = false,
    this.shiftSkipped = false,
    this.onShiftSkippedChanged,
    this.endTimeOptional = true,
    this.showRecurrence = true,
    this.recurrenceUntil,
    this.onRecurrenceUntilChanged,
    this.recurrenceFirstDate,
    this.customRrule,
    this.isGift = false,
    this.onGiftChanged,
    this.autofocusNote = false,
    this.autofocusTitle = false,
    this.showChecklistComposer = true,
    this.extraWindows,
    this.onAddExtraWindow,
    this.onRemoveExtraWindow,
  });

  final CalendarEntryKind kind;
  final TextEditingController titleController;
  final TextEditingController startController;
  final TextEditingController endController;
  final TextEditingController notesController;
  final TextEditingController incomeController;
  final TextEditingController pomodoroWorkController;
  final TextEditingController pomodoroBreakController;
  final TextEditingController overtimeController;
  final TextEditingController unpaidMinutesController;
  final Color selectedColor;
  final ValueChanged<Color> onColorChanged;
  final List<ChecklistItem> checklist;
  final ValueChanged<List<ChecklistItem>> onChecklistChanged;
  final GlobalKey<ChecklistEditorState> checklistEditorKey;
  final List<NoteAttachment> attachments;
  final ValueChanged<List<NoteAttachment>> onAttachmentsChanged;
  final String attachmentsEventId;
  final ValueChanged<String> onAttachmentsError;
  final bool pomodoroEnabled;
  final ValueChanged<bool> onPomodoroEnabledChanged;
  final RecurrencePreset recurrence;
  final ValueChanged<RecurrencePreset> onRecurrenceChanged;
  final int? reminderMinutesBefore;
  final ValueChanged<int?> onReminderChanged;
  final bool showMoreOptions;
  final VoidCallback onToggleMoreOptions;
  final bool showKindSelector;
  final ValueChanged<CalendarEntryKind>? onKindChanged;
  final bool isScheduleEvent;
  final bool shiftSkipped;
  final ValueChanged<bool>? onShiftSkippedChanged;
  final bool endTimeOptional;
  final bool showRecurrence;
  final DateTime? recurrenceUntil;
  final ValueChanged<DateTime?>? onRecurrenceUntilChanged;
  final DateTime? recurrenceFirstDate;
  final String? customRrule;
  final bool isGift;
  final ValueChanged<bool>? onGiftChanged;
  final bool autofocusNote;
  final bool autofocusTitle;
  final bool showChecklistComposer;
  final List<ExtraTimeWindowControllers>? extraWindows;
  final VoidCallback? onAddExtraWindow;
  final ValueChanged<int>? onRemoveExtraWindow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showKindSelector && onKindChanged != null)
          EventFormCard(
            children: [
              CalendarEntryKindSelector(value: kind, onChanged: onKindChanged!),
            ],
          ),
        if (kind == CalendarEntryKind.note && !isScheduleEvent) ...[
          EventFormCard(
            children: [
              TextField(
                controller: notesController,
                decoration: InputDecoration(
                  labelText: l10n.notes,
                  alignLabelWithHint: true,
                ),
                autofocus: autofocusNote,
                minLines: 3,
                maxLines: 6,
              ),
              NoteAttachmentsSection(
                eventId: attachmentsEventId,
                attachments: attachments,
                onChanged: onAttachmentsChanged,
                onError: onAttachmentsError,
              ),
              EventMoreOptionsButton(
                expanded: showMoreOptions,
                onPressed: onToggleMoreOptions,
              ),
              if (showMoreOptions) ...[
                TextField(
                  controller: titleController,
                  decoration: InputDecoration(
                    labelText: l10n.noteTitleOptional,
                  ),
                ),
                EventFinanceFields(
                  amountController: incomeController,
                  isGift: isGift,
                  onGiftChanged: onGiftChanged,
                ),
              ],
            ],
          ),
        ] else if (kind == CalendarEntryKind.checklist && !isScheduleEvent) ...[
          EventFormCard(
            children: [
              TextField(
                controller: titleController,
                decoration: InputDecoration(labelText: l10n.title),
                autofocus: autofocusTitle,
              ),
              ChecklistEditor(
                key: checklistEditorKey,
                items: checklist,
                onChanged: onChecklistChanged,
                showComposer: showChecklistComposer,
              ),
              EventMoreOptionsButton(
                expanded: showMoreOptions,
                onPressed: onToggleMoreOptions,
              ),
              if (showMoreOptions)
                EventPomodoroFields(
                  enabled: pomodoroEnabled,
                  onEnabledChanged: onPomodoroEnabledChanged,
                  workController: pomodoroWorkController,
                  breakController: pomodoroBreakController,
                ),
            ],
          ),
        ] else ...[
          EventFormCard(
            children: [
              TextField(
                controller: titleController,
                decoration: InputDecoration(labelText: l10n.title),
                autofocus: autofocusTitle,
              ),
              const SizedBox(height: AlmanacSpacing.sm),
              if (kind == CalendarEntryKind.event && !isScheduleEvent)
                EventScheduleBlock(
                  showDates: false,
                  startController: startController,
                  endController: endController,
                  extras: extraWindows ?? const [],
                  onAddExtra: onAddExtraWindow ?? () {},
                  onRemoveExtra: onRemoveExtraWindow ?? (_) {},
                  reminderMinutesBefore: reminderMinutesBefore,
                  onReminderChanged: onReminderChanged,
                  endTimeOptional: endTimeOptional,
                )
              else ...[
                AlmanacTimeRangeFields(
                  startController: startController,
                  endController: endController,
                  startLabel: l10n.startTime,
                  endLabel: l10n.endTime,
                  endOptional: endTimeOptional,
                ),
                if (kind == CalendarEntryKind.event) ...[
                  const SizedBox(height: AlmanacSpacing.sm),
                  ReminderField(
                    eventStartTime: startController.text,
                    minutesBefore: reminderMinutesBefore,
                    onChanged: onReminderChanged,
                  ),
                ],
              ],
              if (isScheduleEvent) ...[
                const SizedBox(height: AlmanacSpacing.sm),
                TextField(
                  controller: notesController,
                  decoration: InputDecoration(
                    labelText: l10n.notes,
                    alignLabelWithHint: true,
                  ),
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: AlmanacSpacing.sm),
                AlmanacSwitchTile(
                  title: Text(l10n.shiftSkippedLabel),
                  subtitle: Text(
                    l10n.shiftSkippedHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  value: shiftSkipped,
                  onChanged: onShiftSkippedChanged,
                ),
                if (!shiftSkipped) ...[
                  const SizedBox(height: AlmanacSpacing.xs),
                  TextField(
                    controller: unpaidMinutesController,
                    decoration: InputDecoration(
                      labelText: l10n.unpaidMinutesLabel,
                      hintText: l10n.unpaidMinutesHint,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: AlmanacSpacing.xs),
                  TextField(
                    controller: overtimeController,
                    decoration: InputDecoration(
                      labelText: l10n.overtimeFieldLabel,
                      hintText: l10n.overtimeFieldHint,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ],
              ],
              if (kind == CalendarEntryKind.event) ...[
                const SizedBox(height: AlmanacSpacing.md),
                EventColorSection(
                  color: selectedColor,
                  onChanged: onColorChanged,
                ),
                if (showRecurrence && !isScheduleEvent) ...[
                  const SizedBox(height: AlmanacSpacing.sm),
                  DropdownButtonFormField<RecurrencePreset>(
                    initialValue: recurrence,
                    isExpanded: true,
                    borderRadius: AlmanacFieldLayout.dropdownMenu,
                    decoration: InputDecoration(labelText: l10n.recurrence),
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
                    const SizedBox(height: AlmanacSpacing.xs),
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
                const SizedBox(height: AlmanacSpacing.sm),
                EventMoreOptionsButton(
                  expanded: showMoreOptions,
                  onPressed: onToggleMoreOptions,
                ),
                if (showMoreOptions) ...[
                  if (recurrence != RecurrencePreset.none &&
                      recurrence != RecurrencePreset.custom &&
                      onRecurrenceUntilChanged != null &&
                      recurrenceFirstDate != null) ...[
                    const SizedBox(height: AlmanacSpacing.sm),
                    RecurrenceUntilField(
                      recurrenceUntil: recurrenceUntil,
                      onChanged: onRecurrenceUntilChanged!,
                      firstDate: recurrenceFirstDate!,
                    ),
                  ],
                  const SizedBox(height: AlmanacSpacing.sm),
                  EventPomodoroFields(
                    enabled: pomodoroEnabled,
                    onEnabledChanged: onPomodoroEnabledChanged,
                    workController: pomodoroWorkController,
                    breakController: pomodoroBreakController,
                  ),
                ],
                if (!isScheduleEvent) ...[
                  const SizedBox(height: AlmanacSpacing.sm),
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
              ],
            ],
          ),
        ],
        if (kind != CalendarEntryKind.event)
          EventFormCard(
            children: [
              EventColorSection(
                color: selectedColor,
                onChanged: onColorChanged,
              ),
            ],
          ),
      ],
    );
  }
}
