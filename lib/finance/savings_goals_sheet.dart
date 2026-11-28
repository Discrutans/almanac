import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../calendar/event_time_utils.dart';
import '../calendar/widgets/forms/event_form_sections.dart';
import 'savings_calculator.dart';
import 'savings_goal_calendar_projection.dart';
import 'savings_goal_types.dart';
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

part 'savings_goals_list.dart';
part 'savings_goals_editor.dart';
part 'savings_goals_actions.dart';

/// Управление целями накопления активного профиля.
class SavingsGoalsSheet extends ConsumerStatefulWidget {
  const SavingsGoalsSheet({
    super.key,
    this.placement = AlmanacSheetPlacement.top,
    this.embedded = false,
    this.onFormOpenChanged,
  });

  final AlmanacSheetPlacement placement;
  final bool embedded;
  final void Function(bool open, {required bool editing})? onFormOpenChanged;

  static const addTileKey = ValueKey<String>('savings-goal-add');

  static Future<void> show(
    BuildContext context, {
    AlmanacSheetPlacement placement = AlmanacSheetPlacement.top,
  }) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      placement: placement,
      title: l10n.savingsGoalsTitle,
      size: AlmanacPanelSize.cover,
      scrollable: false,
      child: SavingsGoalsSheet(placement: placement),
    );
  }

  /// Открывает форму цели (из списка целей или с календаря).
  static Future<void> openGoalForm(
    BuildContext context,
    WidgetRef ref, {
    SavingsGoal? existing,
    AlmanacSheetPlacement placement = AlmanacSheetPlacement.top,
  }) async {
    final active = ref.read(activeProfileNotifierProvider);
    final repo = ref.read(savingsGoalRepositoryProvider);
    final l10n = AppLocalizations.of(context);

    await showAlmanacSheet<void>(
      context: context,
      placement: placement,
      size: AlmanacPanelSize.cover,
      title: existing == null
          ? l10n.newSavingsGoalTitle
          : l10n.editSavingsGoalTitle,
      child: _SavingsGoalFormDialog(
        existing: existing,
        onPersist: (result) async {
          final goal = SavingsGoal(
            id: existing?.id ?? 'goal-${DateTime.now().microsecondsSinceEpoch}',
            profileId: active.id,
            title: result.title,
            targetAmount: result.targetAmount,
            targetDate: result.targetDate,
            note: result.note,
            monthlyLivingExpenses: result.monthlyLivingExpenses,
            savedAmount: result.savedAmount,
            colorValue: result.colorValue,
            payRhythm: result.payRhythm,
            payday1Day: result.payday1Day,
            payday2Day: result.payday2Day,
            advanceShare: result.advanceShare,
            cushionMonths: result.cushionMonths,
            createdAt: existing?.createdAt ?? DateTime.now(),
          );

          if (existing == null) {
            repo.add(goal);
          } else {
            repo.update(profileId: active.id, goal: goal);
          }
          ref.read(savingsGoalsVersionProvider.notifier).state++;
        },
      ),
    );
  }

  @override
  ConsumerState<SavingsGoalsSheet> createState() => SavingsGoalsSheetState();
}
