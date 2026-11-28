part of 'savings_goals_sheet.dart';

class SavingsGoalsSheetState extends ConsumerState<SavingsGoalsSheet>
    with _SavingsGoalsActions {
  final _formKey = GlobalKey<_SavingsGoalFormDialogState>();

  bool get isFormOpen => _formOpen;

  Future<void> submitForm() async {
    await _formKey.currentState?.submit();
  }

  void closeForm() {
    if (_formOpen) {
      _closeGoalForm();
      _reload();
      return;
    }
    widget.onFormOpenChanged?.call(false, editing: false);
  }

  @override
  void dispose() {
    if (_formOpen) {
      widget.onFormOpenChanged?.call(false, editing: false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(savingsGoalsVersionProvider);
    final active = ref.watch(activeProfileNotifierProvider);
    final repo = ref.read(savingsGoalRepositoryProvider);
    final goals = repo.getForProfile(active.id);
    final l10n = AppLocalizations.of(context);

    if (_formOpen) {
      final form = _SavingsGoalFormDialog(
        key: _formKey,
        existing: _formExisting,
        embedded: true,
        onClose: closeForm,
        onPersist: (result) => _persistGoal(_formExisting, result),
      );
      if (!widget.embedded) return form;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AlmanacSpacing.sm,
              AlmanacSpacing.sm,
              AlmanacSpacing.sm,
              0,
            ),
            child: Text(
              _formExisting != null
                  ? l10n.editSavingsGoalTitle
                  : l10n.newSavingsGoalTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          Expanded(child: form),
        ],
      );
    }

    final body = AlmanacSheetPrimaryScroll(
      slivers: [
        SliverToBoxAdapter(
          child: Text(
            l10n.savingsGoalsProfileHint(active.name),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AlmanacSpacing.md),
            child: FilledButton.icon(
              key: SavingsGoalsSheet.addTileKey,
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.savings_outlined),
              label: Text(l10n.addSavingsGoal),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AlmanacSpacing.md)),
        if (goals.isEmpty)
          SliverToBoxAdapter(
            child: AlmanacEmptyState(
              icon: Icons.savings_outlined,
              message: l10n.savingsGoalsEmptyHint,
            ),
          )
        else
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < goals.length; i++) ...[
                  if (i > 0) const SizedBox(height: AlmanacSpacing.xs),
                  _SavingsGoalListCard(
                    goal: goals[i],
                    plan: computeSavingsPlan(goal: goals[i]),
                    l10n: l10n,
                    onEdit: () => _openForm(context, existing: goals[i]),
                    onDelete: () => _deleteGoal(context, goals[i]),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
    if (!widget.embedded) return body;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AlmanacSpacing.sm,
        AlmanacSpacing.sm,
        AlmanacSpacing.sm,
        AlmanacSpacing.md,
      ),
      child: body,
    );
  }
}

class _SavingsGoalListCard extends StatelessWidget {
  const _SavingsGoalListCard({
    required this.goal,
    required this.plan,
    required this.l10n,
    required this.onEdit,
    required this.onDelete,
  });

  final SavingsGoal goal;
  final SavingsPlanSummary plan;
  final AppLocalizations l10n;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final color = Color(goal.effectiveColorValue);
    final fill = Color.alphaBlend(
      color.withValues(alpha: 0.34),
      scheme.surfaceContainerHigh,
    );
    final pattern =
        '${l10n.eventFormDateShort(goal.targetDate)} · ${l10n.savingsPayRhythmLabel(goal.payRhythm)}';
    final rate = _rateLine();

    return Material(
      color: fill,
      borderRadius: AlmanacRadius.card,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        borderRadius: AlmanacRadius.card,
        child: Padding(
          padding: AlmanacSpacing.cardPadding,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      goal.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AlmanacSpacing.xs),
                    Wrap(
                      spacing: AlmanacSpacing.xs,
                      runSpacing: AlmanacSpacing.xxs,
                      children: [
                        _SavingsAmountChip(
                          label: formatMoney(goal.savedAmount),
                        ),
                        _SavingsAmountChip(
                          label: formatMoney(goal.targetAmount),
                        ),
                      ],
                    ),
                    const SizedBox(height: AlmanacSpacing.xs),
                    Text(
                      pattern,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                    if (rate != null) ...[
                      const SizedBox(height: AlmanacSpacing.xxs),
                      Text(
                        rate,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              AlmanacIconButton(
                icon: Icons.delete_outline,
                tooltip: l10n.delete,
                variant: AlmanacIconButtonVariant.ghost,
                iconColor: context.almanacColors.danger,
                onPressed: onDelete,
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  String? _rateLine() {
    if (plan.remainingAmount <= 0) return null;
    if (plan.advanceContribution > 0 || plan.salaryContribution > 0) {
      return l10n.savingsGoalPaydaySplit(
        formatMoney(plan.advanceContribution),
        formatMoney(plan.salaryContribution),
      );
    }
    return l10n.savingsGoalPerMonth(formatMoney(plan.monthlySavingsNeeded));
  }
}

class _SavingsAmountChip extends StatelessWidget {
  const _SavingsAmountChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: AlmanacRadius.chip,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AlmanacSpacing.xs,
          vertical: AlmanacSpacing.xxs,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }
}
