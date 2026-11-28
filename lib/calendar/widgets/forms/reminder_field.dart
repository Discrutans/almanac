import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../state/app_providers.dart';
import 'event_form_sections.dart';
import 'reminder_offset_block.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
/// Напоминание в форме: флажок. Смещение задаётся в том же окне, что и время.
class ReminderField extends ConsumerWidget {
  const ReminderField({
    super.key,
    this.eventStartTime = '',
    required this.minutesBefore,
    required this.onChanged,
    this.compact = false,
  });

  static const checkboxKey = ValueKey<String>('reminder-checkbox');

  final String eventStartTime;
  final int? minutesBefore;
  final ValueChanged<int?> onChanged;
  final bool compact;

  int _fallbackMinutes(WidgetRef ref) {
    return ref.read(localDataStoreProvider).defaultReminderMinutes ?? 15;
  }

  Future<void> _pickOffset(BuildContext context, WidgetRef ref) async {
    final picked = await showAlmanacReminderOffsetPicker(
      context: context,
      initialMinutes: minutesBefore ?? _fallbackMinutes(ref),
    );
    if (picked == null) return;
    onChanged(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final highlight = context.profileHighlight;
    final checked = minutesBefore != null;
    final summary = checked
        ? l10n.reminderBeforeEventSummary(minutesBefore!)
        : l10n.reminderOffsetHint;

    return CheckboxListTile(
      key: checkboxKey,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: checked,
      title: Text(l10n.reminder),
      subtitle: Text(
        summary,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: checked ? highlight.accentEnd : scheme.onSurfaceVariant,
        ),
      ),
      secondary: IconButton(
        tooltip: l10n.pickReminderTooltip,
        onPressed: () => _pickOffset(context, ref),
        icon: const Icon(Icons.schedule_outlined, size: 20),
      ),
      onChanged: (value) {
        if (value == true) {
          onChanged(minutesBefore ?? _fallbackMinutes(ref));
          return;
        }
        onChanged(null);
      },
    );
  }
}

/// Компактный колокольчик рядом со временем события.
class ReminderIconButton extends ConsumerWidget {
  const ReminderIconButton({
    super.key,
    required this.minutesBefore,
    required this.onChanged,
  });

  static const buttonKey = ValueKey<String>('reminder-icon');

  final int? minutesBefore;
  final ValueChanged<int?> onChanged;

  int _fallbackMinutes(WidgetRef ref) {
    return ref.read(localDataStoreProvider).defaultReminderMinutes ?? 15;
  }

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final picked = await showAlmanacReminderOffsetPicker(
      context: context,
      initialMinutes: minutesBefore ?? _fallbackMinutes(ref),
    );
    if (picked == null) return;
    onChanged(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final on = minutesBefore != null;
    return EventFormSideChip(
      key: buttonKey,
      icon: on
          ? Icons.notifications_active_outlined
          : Icons.notifications_outlined,
      label: on ? l10n.reminderLabel(minutesBefore) : l10n.reminder,
      selected: on,
      tooltip: on
          ? l10n.reminderBeforeEventSummary(minutesBefore!)
          : l10n.reminder,
      onTap: () async {
        if (!on) onChanged(_fallbackMinutes(ref));
        if (!context.mounted) return;
        await _pick(context, ref);
      },
      onLongPress: on ? () => onChanged(null) : null,
    );
  }
}
