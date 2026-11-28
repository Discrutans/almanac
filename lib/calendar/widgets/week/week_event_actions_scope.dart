import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/ui/almanac_action_tile.dart';
import '../../../core/ui/almanac_sheets.dart';
import '../../calendar_types.dart';
import '../event_list_item.dart';

/// Колбэки контекстного меню события недели.
class WeekEventActionsScope extends InheritedWidget {
  const WeekEventActionsScope({
    super.key,
    required this.onOpen,
    this.onDuplicate,
    this.onDelete,
    required super.child,
  });

  final ValueChanged<AppEvent> onOpen;
  final ValueChanged<AppEvent>? onDuplicate;
  final EventDeleteCallback? onDelete;

  static WeekEventActionsScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<WeekEventActionsScope>();
  }

  Future<void> showMenu(BuildContext context, AppEvent event) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      title: event.title,
      size: AlmanacPanelSize.hug,
      child: Builder(
        builder: (sheetContext) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AlmanacActionTile(
                icon: Icons.open_in_new_rounded,
                title: l10n.openEntryAction,
                onTap: () {
                  Navigator.pop(sheetContext);
                  onOpen(event);
                },
              ),
              if (onDuplicate != null)
                AlmanacActionTile(
                  icon: Icons.copy_outlined,
                  title: l10n.duplicateEntry,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    onDuplicate!(event);
                  },
                ),
              if (onDelete != null)
                AlmanacActionTile(
                  icon: Icons.delete_outline,
                  title: l10n.delete,
                  destructive: true,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    unawaited(onDelete!(event));
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  bool updateShouldNotify(WeekEventActionsScope oldWidget) {
    return onOpen != oldWidget.onOpen ||
        onDuplicate != oldWidget.onDuplicate ||
        onDelete != oldWidget.onDelete;
  }
}
