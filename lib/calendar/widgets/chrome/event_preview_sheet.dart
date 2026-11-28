import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/events/recurrence_engine.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_buttons.dart';
import '../../../core/ui/almanac_form_panel.dart';
import '../../../core/ui/almanac_link_text.dart';
import '../../../core/ui/almanac_sheets.dart';
import '../../../pomodoro/pomodoro_live_indicator.dart';
import '../../../pomodoro/pomodoro_timer_sheet.dart';
import '../../calendar_entry_capabilities.dart';
import '../../calendar_types.dart';
import '../../event_display_info.dart';
import '../../event_profile_visual.dart';
import '../forms/checklist_view.dart';
import '../forms/edit_event_dialog.dart';
import '../forms/note_attachments_section.dart';

/// Просмотр записи: «Изменить» открывает форму в этой же панели.
class EventPreviewSheet extends StatefulWidget {
  const EventPreviewSheet({
    super.key,
    required this.event,
    required this.activeProfileId,
    this.onSave,
    this.onDelete,
    this.onRevertOverride,
    this.onEditSavings,
    this.onEventUpdated,
    this.onDuplicate,
    this.existingEvents = const [],
    this.allowDelete = true,
    this.allowRevertOverride = false,
    this.profileLabel,
    this.profileSeedColor,
    this.startInEdit = false,
    this.allowEdit = true,
    this.acquireEditLock,
    this.releaseEditLock,
    this.actionLabel,
    this.onAction,
    this.embedded = false,
    this.onClose,
    this.onEditingChanged,
  });

  final AppEvent event;
  final String activeProfileId;
  final EditEventSaveCallback? onSave;
  final Future<void> Function(AppEvent event)? onDelete;
  final Future<void> Function(AppEvent event)? onRevertOverride;
  final VoidCallback? onEditSavings;
  final ValueChanged<AppEvent>? onEventUpdated;
  final Future<void> Function(AppEvent event)? onDuplicate;
  final List<AppEvent> existingEvents;
  final bool allowDelete;
  final bool allowRevertOverride;
  final String? profileLabel;
  final Color? profileSeedColor;
  final bool startInEdit;
  final bool allowEdit;
  final Future<bool> Function()? acquireEditLock;
  final Future<void> Function()? releaseEditLock;
  final String? actionLabel;
  final Future<void> Function()? onAction;
  final bool embedded;
  final VoidCallback? onClose;
  final ValueChanged<bool>? onEditingChanged;

  static Future<void> show({
    required BuildContext context,
    required AppEvent event,
    required String activeProfileId,
    EditEventSaveCallback? onSave,
    Future<void> Function(AppEvent event)? onDelete,
    Future<void> Function(AppEvent event)? onRevertOverride,
    VoidCallback? onEditSavings,
    ValueChanged<AppEvent>? onEventUpdated,
    Future<void> Function(AppEvent event)? onDuplicate,
    List<AppEvent> existingEvents = const [],
    bool allowDelete = true,
    bool allowRevertOverride = false,
    String? profileLabel,
    Color? profileSeedColor,
    bool startInEdit = false,
    bool allowEdit = true,
    Future<bool> Function()? acquireEditLock,
    Future<void> Function()? releaseEditLock,
    String? actionLabel,
    Future<void> Function()? onAction,
    AlmanacPanelSize size = AlmanacPanelSize.expanded,
    bool compactWidth = true,
  }) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      title: l10n.viewEntryTitleForKind(event.kind),
      size: size,
      compactWidth: compactWidth,
      child: EventPreviewSheet(
        event: event,
        activeProfileId: activeProfileId,
        onSave: onSave,
        onDelete: onDelete,
        onRevertOverride: onRevertOverride,
        onEditSavings: onEditSavings,
        onEventUpdated: onEventUpdated,
        onDuplicate: onDuplicate,
        existingEvents: existingEvents,
        allowDelete: allowDelete,
        allowRevertOverride: allowRevertOverride,
        profileLabel: profileLabel,
        profileSeedColor: profileSeedColor,
        startInEdit: startInEdit && allowEdit,
        allowEdit: allowEdit,
        acquireEditLock: acquireEditLock,
        releaseEditLock: releaseEditLock,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
  }

  @override
  State<EventPreviewSheet> createState() => EventPreviewSheetState();
}

class EventPreviewSheetState extends State<EventPreviewSheet> {
  final _editKey = GlobalKey<EditEventDialogState>();
  late var _editing =
      widget.startInEdit &&
      widget.acquireEditLock == null &&
      !widget.event.isSavingsGoal;
  var _openingEditor = false;
  String? _lockMessage;
  late AppEvent _event;
  final _noteAppendController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _event = widget.event;
    if (widget.startInEdit && widget.event.isSavingsGoal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_beginEdit());
      });
      return;
    }
    if (widget.startInEdit &&
        widget.acquireEditLock != null &&
        !widget.event.isSavingsGoal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_beginEdit());
      });
    }
  }

  @override
  void didUpdateWidget(covariant EventPreviewSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.event != widget.event) {
      _event = widget.event;
    }
  }

  @override
  void dispose() {
    _noteAppendController.dispose();
    final release = widget.releaseEditLock;
    if (release != null) {
      unawaited(release());
    }
    super.dispose();
  }

  Future<void> beginEdit() => _beginEdit();

  Future<void> cancelEdit() => _leaveEditor();

  Future<void> submit() async {
    if (_editing) {
      await _editKey.currentState?.submit();
      return;
    }
    _dismiss();
  }

  void _dismiss() {
    if (widget.embedded) {
      widget.onClose?.call();
      return;
    }
    Navigator.of(context).pop();
  }

  void _openEditor() {
    unawaited(_beginEdit());
  }

  Future<void> _beginEdit() async {
    if (_openingEditor || _editing) return;
    if (widget.event.isSavingsGoal) {
      final openSavings = widget.onEditSavings;
      if (openSavings == null) return;
      _dismiss();
      openSavings();
      return;
    }
    if (widget.onSave == null) return;
    final acquire = widget.acquireEditLock;
    if (acquire != null) {
      setState(() => _openingEditor = true);
      final ok = await acquire();
      if (!mounted) return;
      setState(() => _openingEditor = false);
      if (!ok) {
        setState(
          () => _lockMessage = AppLocalizations.of(context).eventLockedByOther,
        );
        return;
      }
    }
    setState(() {
      _lockMessage = null;
      _editing = true;
    });
    widget.onEditingChanged?.call(true);
  }

  Future<void> _leaveEditor() async {
    await widget.releaseEditLock?.call();
    if (!mounted) return;
    setState(() => _editing = false);
    widget.onEditingChanged?.call(false);
  }

  Future<void> _duplicate() async {
    final duplicate = widget.onDuplicate;
    if (duplicate == null) return;
    final event = _event;
    _dismiss();
    await duplicate(event);
  }

  void _commit(AppEvent updated) {
    setState(() => _event = updated);
    widget.onEventUpdated?.call(updated);
  }

  Future<void> _deleteFromMenu() async {
    final delete = widget.onDelete;
    if (delete == null) return;
    final event = _event;
    _dismiss();
    await delete(event);
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (_editing && widget.onSave != null) {
      child = EditEventDialog(
        key: _editKey,
        event: _event,
        existingEvents: widget.existingEvents,
        onSave:
            (event, {recurrenceScope = RecurrenceEditScope.wholeSeries}) async {
              await widget.onSave!(event, recurrenceScope: recurrenceScope);
              if (mounted) setState(() => _event = event);
            },
        onDelete: widget.onDelete,
        onRevertOverride: widget.onRevertOverride,
        allowDelete: widget.allowDelete,
        allowRevertOverride: widget.allowRevertOverride,
        onCancel: () => unawaited(_leaveEditor()),
        onDismiss: widget.embedded ? widget.onClose : null,
        embedded: widget.embedded,
      );
    } else {
      child = _buildPreview(context);
    }
    if (!widget.embedded) return child;
    return AlmanacSheetFormHost(
      padding: const EdgeInsets.fromLTRB(
        AlmanacSpacing.sm,
        AlmanacSpacing.sm,
        AlmanacSpacing.sm,
        AlmanacSpacing.md,
      ),
      onScrollNotification: (_) => false,
      child: child,
    );
  }

  Widget _buildPreview(BuildContext context) {
    final event = _event;
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final marker = eventMarkerColor(event, widget.activeProfileId);
    final display = EventDisplayInfo.from(
      event,
      l10n,
      profileLabel: widget.profileLabel,
      omitEventTime: true,
      omitChecklistProgress: event.kind == CalendarEntryKind.checklist,
    );
    final showHeading =
        !(event.kind == CalendarEntryKind.note && event.isAutoDerivedNoteTitle);
    final notesBody = event.kind == CalendarEntryKind.note
        ? (event.isAutoDerivedNoteTitle
              ? event.notes?.trim()
              : event.noteDisplaySecondary)
        : null;
    final detailLines = [
      for (final line in display.detailLines)
        if (notesBody == null || line != notesBody) line,
    ];
    final metaChips = [
      for (final chip in display.metaChips)
        if (chip.icon != Icons.attach_file_outlined) chip,
    ];
    final day = event.start.toLocal();

    return AlmanacFormPanel(
      actions: widget.embedded
          ? null
          : widget.onAction == null || widget.actionLabel == null
          ? const SizedBox.shrink()
          : SizedBox(
              width: double.infinity,
              height: AlmanacSizes.buttonHeight,
              child: FilledButton(
                onPressed: () => unawaited(widget.onAction!()),
                child: Text(widget.actionLabel!),
              ),
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: marker,
                  borderRadius: AlmanacRadius.control,
                ),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    display.listIcon,
                    color: AlmanacBrand.onFill(marker),
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: AlmanacSpacing.sm),
              Expanded(
                child: SizedBox(
                  height: AlmanacSizes.buttonHeight,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: showHeading
                        ? AlmanacLinkText(
                            display.title,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
              const SizedBox(width: AlmanacSpacing.xxs),
              if (widget.allowEdit && !widget.embedded)
                _PreviewEditButton(onEdit: _openEditor, busy: _openingEditor),
              if (_canDuplicate || _canDelete) ...[
                if (widget.allowEdit && !widget.embedded)
                  const SizedBox(width: AlmanacSpacing.xxs),
                _PreviewActionButtons(
                  canDuplicate: _canDuplicate,
                  canDelete: _canDelete,
                  onDuplicate: () => unawaited(_duplicate()),
                  onDelete: () => unawaited(_deleteFromMenu()),
                ),
              ],
            ],
          ),
          if (_lockMessage != null ||
              (!widget.allowEdit && widget.acquireEditLock != null)) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            Text(
              _lockMessage ?? AppLocalizations.of(context).eventLockedByOther,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(left: 40 + AlmanacSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.isUndated ? l10n.undatedEntryLabel : l10n.fullDate(day),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (display.timeRange != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    display.timeRange!,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (display.isScheduleEvent) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            Text(
              l10n.fromWorkSchedule,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          if (widget.profileLabel != null) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: (widget.profileSeedColor ?? scheme.primary).withValues(
                    alpha: 0.14,
                  ),
                  borderRadius: AlmanacRadius.chip,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlmanacSpacing.xs,
                    vertical: 4,
                  ),
                  child: Text(
                    widget.profileLabel!,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: widget.profileSeedColor ?? scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (metaChips.isNotEmpty) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            Wrap(
              spacing: AlmanacSpacing.xs,
              runSpacing: AlmanacSpacing.xs,
              children: [
                for (final chip in metaChips)
                  _PreviewChip(
                    icon: chip.icon,
                    label: chip.label ?? chip.tooltip,
                  ),
              ],
            ),
          ],
          if (notesBody != null && notesBody.isNotEmpty) ...[
            const SizedBox(height: AlmanacSpacing.md),
            AlmanacLinkText(
              notesBody,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(height: 1.35),
            ),
          ],
          if (event.kind != CalendarEntryKind.note)
            for (final line in detailLines) ...[
              const SizedBox(height: AlmanacSpacing.sm),
              AlmanacLinkText(
                line,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                  height: 1.35,
                ),
              ),
            ],
          if (event.kind == CalendarEntryKind.note)
            for (final line in detailLines)
              if (line != l10n.notes) ...[
                const SizedBox(height: AlmanacSpacing.sm),
                AlmanacLinkText(
                  line,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
          if (event.kind == CalendarEntryKind.note &&
              widget.onEventUpdated != null &&
              widget.allowEdit) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            TextField(
              controller: _noteAppendController,
              decoration: InputDecoration(
                hintText: l10n.addDescriptionHint,
                isDense: true,
              ),
              minLines: 1,
              maxLines: 2,
              textInputAction: TextInputAction.done,
              onSubmitted: (value) {
                final line = value.trim();
                if (line.isEmpty) return;
                final body = (event.notes ?? '').trim();
                final next = body.isEmpty ? line : '$body\n$line';
                _noteAppendController.clear();
                _commit(event.copyWith(notes: next));
              },
            ),
          ],
          if (event.kind == CalendarEntryKind.checklist) ...[
            const SizedBox(height: AlmanacSpacing.md),
            ChecklistView(
              items: event.checklist,
              compact: true,
              progressColor: event.color,
              onChanged: widget.onEventUpdated == null || !widget.allowEdit
                  ? null
                  : (items) => _commit(event.copyWith(checklist: items)),
            ),
          ],
          if (event.hasAttachments ||
              (event.kind == CalendarEntryKind.note &&
                  widget.onEventUpdated != null &&
                  widget.allowEdit)) ...[
            const SizedBox(height: AlmanacSpacing.md),
            NoteAttachmentsSection(
              eventId: event.id,
              attachments: event.attachments,
              onChanged: widget.onEventUpdated == null
                  ? (_) {}
                  : (attachments) =>
                        _commit(event.copyWith(attachments: attachments)),
              readOnly: widget.onEventUpdated == null || !widget.allowEdit,
            ),
          ],
          if (event.hasPomodoro) ...[
            const SizedBox(height: AlmanacSpacing.md),
            PomodoroLiveIndicator(
              event: event,
              onEventUpdated: widget.onEventUpdated,
              expandToWidth: true,
            ),
          ] else if (event.capabilities.canSetPomodoro &&
              widget.onEventUpdated != null) ...[
            const SizedBox(height: AlmanacSpacing.md),
            OutlinedButton.icon(
              onPressed: () {
                PomodoroTimerSheet.show(
                  context,
                  event: event,
                  onEventUpdated: widget.onEventUpdated!,
                );
              },
              icon: const Icon(Icons.timer_outlined),
              label: Text(l10n.pomodoroOpenTimer),
            ),
          ],
        ],
      ),
    );
  }

  bool get _canDuplicate => widget.onDuplicate != null;

  bool get _canDelete => widget.allowDelete && widget.onDelete != null;
}

class _PreviewActionButtons extends StatelessWidget {
  const _PreviewActionButtons({
    required this.canDuplicate,
    required this.canDelete,
    required this.onDuplicate,
    required this.onDelete,
  });

  final bool canDuplicate;
  final bool canDelete;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (canDuplicate)
          AlmanacIconButton(
            icon: Icons.copy_outlined,
            tooltip: l10n.duplicateEntry,
            variant: AlmanacIconButtonVariant.surface,
            onPressed: onDuplicate,
          ),
        if (canDuplicate && canDelete)
          const SizedBox(width: AlmanacSpacing.xxs),
        if (canDelete)
          AlmanacIconButton(
            icon: Icons.delete_outline,
            tooltip: l10n.delete,
            variant: AlmanacIconButtonVariant.surface,
            iconColor: context.almanacColors.danger,
            onPressed: onDelete,
          ),
      ],
    );
  }
}

class _PreviewEditButton extends StatelessWidget {
  const _PreviewEditButton({required this.onEdit, this.busy = false});

  final VoidCallback onEdit;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerUp: busy ? null : (_) => onEdit(),
      child: Material(
        color: scheme.primary.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: AlmanacRadius.chip,
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.28)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : onEdit,
          child: SizedBox(
            height: AlmanacSizes.buttonHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AlmanacSpacing.sm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.primary,
                      ),
                    )
                  else
                    Icon(Icons.edit_outlined, size: 18, color: scheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    l10n.edit,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewChip extends StatelessWidget {
  const _PreviewChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.9),
        borderRadius: AlmanacRadius.chip,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: scheme.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
