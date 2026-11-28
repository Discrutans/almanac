import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/ui/almanac_action_tile.dart';
import '../../../core/ui/almanac_sheets.dart';

/// Быстрые действия по дате (long-press вне month).
class DayDateActionsSheet {
  DayDateActionsSheet._();

  static Future<void> show({
    required BuildContext context,
    required DateTime date,
    required VoidCallback onCreate,
    required VoidCallback onViewDay,
    VoidCallback? onOpenWeek,
    bool canCreate = true,
  }) {
    final l10n = AppLocalizations.of(context);

    return showAlmanacSheet<void>(
      context: context,
      placement: AlmanacSheetPlacement.bottom,
      title: l10n.dateActionsTitle(date),
      size: AlmanacPanelSize.hug,
      child: Builder(
        builder: (sheetContext) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canCreate)
                AlmanacActionTile(
                  icon: Icons.add_circle_outline,
                  title: l10n.createForDayAction,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    onCreate();
                  },
                ),
              AlmanacActionTile(
                icon: Icons.event_note_outlined,
                title: l10n.viewDayEvents,
                onTap: () {
                  Navigator.pop(sheetContext);
                  onViewDay();
                },
              ),
              if (onOpenWeek != null)
                AlmanacActionTile(
                  icon: Icons.view_week_outlined,
                  title: l10n.openWeekViewAction,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    onOpenWeek();
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}
