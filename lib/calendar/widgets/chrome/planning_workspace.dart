import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/ui/almanac_segmented_bar.dart';
import '../../../finance/savings_goals_sheet.dart';
import '../../../schedules/work_schedule_sheet.dart';

enum PlanningSegment { schedule, savings }

final planningWorkspaceRequestProvider = StateProvider<PlanningSegment?>(
  (ref) => null,
);

void requestPlanningWorkspace(WidgetRef ref, PlanningSegment segment) {
  ref.read(planningWorkspaceRequestProvider.notifier).state = segment;
}

class PlanningSegmentBar extends StatelessWidget {
  const PlanningSegmentBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final PlanningSegment selected;
  final ValueChanged<PlanningSegment> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlmanacSegmentedBar<PlanningSegment>(
      values: const [PlanningSegment.schedule, PlanningSegment.savings],
      selected: selected,
      onChanged: onChanged,
      labelOf: (value) => switch (value) {
        PlanningSegment.schedule => l10n.entryKindWorkSchedule,
        PlanningSegment.savings => l10n.statSavingsGoals,
      },
    );
  }
}

class PlanningWorkspaceBody extends StatelessWidget {
  const PlanningWorkspaceBody({
    super.key,
    required this.segment,
    this.scheduleSheetKey,
    this.savingsSheetKey,
    this.onFormOpenChanged,
  });

  final PlanningSegment segment;
  final GlobalKey<WorkScheduleSheetState>? scheduleSheetKey;
  final GlobalKey<SavingsGoalsSheetState>? savingsSheetKey;
  final void Function(bool open, {required bool editing})? onFormOpenChanged;

  @override
  Widget build(BuildContext context) {
    return switch (segment) {
      PlanningSegment.schedule => WorkScheduleSheet(
        key: scheduleSheetKey,
        embedded: true,
        onFormOpenChanged: onFormOpenChanged,
      ),
      PlanningSegment.savings => SavingsGoalsSheet(
        key: savingsSheetKey,
        embedded: true,
        onFormOpenChanged: onFormOpenChanged,
      ),
    };
  }
}
