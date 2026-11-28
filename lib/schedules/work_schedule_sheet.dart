import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/schedules/cyclic_schedule_generator.dart';
import '../finance/pay_types.dart';
import '../calendar/event_time_interval.dart';
import '../calendar/event_time_utils.dart';
import '../data/profiles/context_profile.dart';
import '../core/localization/app_localizations.dart';
import '../state/app_providers.dart';
import '../core/ui/almanac_dialogs.dart';
import '../core/ui/almanac_sheets.dart';
import '../core/ui/almanac_scroll.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_buttons.dart';
import '../core/ui/almanac_empty_state.dart';
import '../core/ui/almanac_feedback.dart';
import '../core/ui/almanac_form_panel.dart';
import '../core/ui/almanac_time_field.dart';
import '../calendar/widgets/forms/event_form_sections.dart';
import '../calendar/widgets/forms/extra_time_windows_editor.dart';
part 'work_schedule_list.dart';
part 'work_schedule_editor.dart';
part 'work_schedule_actions.dart';

/// Управление циклическими рабочими расписаниями активного профиля.
class WorkScheduleSheet extends ConsumerStatefulWidget {
  const WorkScheduleSheet({
    super.key,
    this.placement = AlmanacSheetPlacement.top,
    this.embedded = false,
    this.onFormOpenChanged,
  });

  final AlmanacSheetPlacement placement;
  final bool embedded;
  final void Function(bool open, {required bool editing})? onFormOpenChanged;

  static const doneButtonKey = ValueKey<String>('work-schedule-done');
  static const addTileKey = ValueKey<String>('work-schedule-add');
  static const formDoneButtonKey = ValueKey<String>('work-schedule-form-done');

  static Future<void> show(
    BuildContext context, {
    AlmanacSheetPlacement placement = AlmanacSheetPlacement.top,
  }) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      placement: placement,
      title: l10n.workSchedules,
      size: AlmanacPanelSize.cover,
      scrollable: false,
      footer: Builder(
        builder: (sheetContext) {
          return KeyedSubtree(
            key: doneButtonKey,
            child: AlmanacDoneButton(
              onPressed: () => Navigator.pop(sheetContext),
            ),
          );
        },
      ),
      child: WorkScheduleSheet(placement: placement),
    );
  }

  @override
  ConsumerState<WorkScheduleSheet> createState() => WorkScheduleSheetState();
}
