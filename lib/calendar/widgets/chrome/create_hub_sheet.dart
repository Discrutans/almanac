import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/ui/almanac_action_tile.dart';
import '../../../core/ui/almanac_sheets.dart';
import '../../../data/profiles/profile_kind.dart';
import '../../calendar_types.dart';

/// Проверено 2026-11-04: не менять без явного запроса.
/// Выбор типа новой записи: событие/заметка/список + расписание и накопления.
enum CreateHubAction {
  event,
  note,
  checklist,
  schedule,
  savings,
  bookingSession,
  collaborativeSession,
}

class CreateHubSheet {
  CreateHubSheet._();

  static Future<CreateHubAction?> show({
    required BuildContext context,
    required ProfileAccess access,
  }) {
    final l10n = AppLocalizations.of(context);
    final actions = <CreateHubAction>[
      if (access.canCreateEvents) ...[
        CreateHubAction.event,
        CreateHubAction.note,
        CreateHubAction.checklist,
      ],
      if (access.canManageSchedules) CreateHubAction.schedule,
      if (access.canCreateEvents) CreateHubAction.savings,
      if (access.canCreateBookingSlots) CreateHubAction.bookingSession,
    ];
    if (actions.isEmpty) return Future.value(null);

    return showAlmanacSheet<CreateHubAction>(
      context: context,
      title: l10n.createEntryTitle,
      size: AlmanacPanelSize.hug,
      child: Builder(
        builder: (sheetContext) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final action in actions)
                AlmanacActionTile(
                  icon: _icon(action),
                  title: _title(l10n, action),
                  subtitle: _hint(l10n, action),
                  onTap: () => Navigator.pop(sheetContext, action),
                ),
            ],
          );
        },
      ),
    );
  }

  static IconData _icon(CreateHubAction action) {
    return switch (action) {
      CreateHubAction.event => Icons.event_outlined,
      CreateHubAction.note => Icons.sticky_note_2_outlined,
      CreateHubAction.checklist => Icons.checklist_rtl_outlined,
      CreateHubAction.schedule => Icons.work_outline,
      CreateHubAction.savings => Icons.savings_outlined,
      CreateHubAction.bookingSession => Icons.event_available_outlined,
      CreateHubAction.collaborativeSession => Icons.groups_outlined,
    };
  }

  static String _title(AppLocalizations l10n, CreateHubAction action) {
    return switch (action) {
      CreateHubAction.event => l10n.entryKindEvent,
      CreateHubAction.note => l10n.entryKindNote,
      CreateHubAction.checklist => l10n.entryKindChecklist,
      CreateHubAction.schedule => l10n.entryKindWorkSchedule,
      CreateHubAction.savings => l10n.entryKindSavingsGoal,
      CreateHubAction.bookingSession => l10n.bookingServiceAction,
      CreateHubAction.collaborativeSession => l10n.createEntryCollaborative,
    };
  }

  static String _hint(AppLocalizations l10n, CreateHubAction action) {
    return switch (action) {
      CreateHubAction.event => l10n.entryKindEventHint,
      CreateHubAction.note => l10n.entryKindNoteHint,
      CreateHubAction.checklist => l10n.entryKindChecklistHint,
      CreateHubAction.schedule => l10n.entryKindWorkScheduleHint,
      CreateHubAction.savings => l10n.entryKindSavingsGoalHint,
      CreateHubAction.bookingSession => l10n.bookingServiceHint,
      CreateHubAction.collaborativeSession =>
        l10n.createEntryCollaborativeHint,
    };
  }

  static CalendarEntryKind? entryKindOf(CreateHubAction action) {
    return switch (action) {
      CreateHubAction.event => CalendarEntryKind.event,
      CreateHubAction.note => CalendarEntryKind.note,
      CreateHubAction.checklist => CalendarEntryKind.checklist,
      _ => null,
    };
  }
}
