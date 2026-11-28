part of 'savings_goals_sheet.dart';

mixin _SavingsGoalsActions on ConsumerState<SavingsGoalsSheet> {
  var _formOpen = false;
  SavingsGoal? _formExisting;

  void _reload() {
    _normalizeStoredGoals();
    ref.read(savingsGoalsVersionProvider.notifier).state++;
    setState(() {});
  }

  void _normalizeStoredGoals() {
    final repo = ref.read(savingsGoalRepositoryProvider);
    final active = ref.read(activeProfileNotifierProvider);
    for (final goal in repo.getForProfile(active.id)) {
      if (goal.colorValue != null) continue;
      repo.update(
        profileId: active.id,
        goal: goal.copyWith(colorValue: defaultSavingsGoalColorValue),
      );
    }
  }

  Future<void> _deleteGoal(BuildContext context, SavingsGoal goal) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.deleteSavingsGoalTitle,
      message: l10n.deleteSavingsGoalConfirm,
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.deleteEvent,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;

    ref
        .read(savingsGoalRepositoryProvider)
        .delete(profileId: goal.profileId, goalId: goal.id);
    _reload();
    if (context.mounted) {
      AlmanacFeedback.showSuccess(context, l10n.savingsGoalDeleted);
    }
  }

  Future<void> _openForm(BuildContext context, {SavingsGoal? existing}) async {
    if (widget.embedded) {
      setState(() {
        _formOpen = true;
        _formExisting = existing;
      });
      final editing = existing != null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onFormOpenChanged?.call(true, editing: editing);
      });
      return;
    }
    await SavingsGoalsSheet.openGoalForm(
      context,
      ref,
      existing: existing,
      placement: widget.placement,
    );
    _reload();
  }

  void _closeGoalForm() {
    setState(() {
      _formOpen = false;
      _formExisting = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFormOpenChanged?.call(false, editing: false);
    });
  }

  Future<void> _persistGoal(
    SavingsGoal? existing,
    _SavingsGoalFormResult result,
  ) {
    final active = ref.read(activeProfileNotifierProvider);
    final repo = ref.read(savingsGoalRepositoryProvider);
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
    return Future.value();
  }
}
