part of '../month_statistics_panel.dart';

int _statsColumnCount(double width) {
  if (width >= 720) return 4;
  if (width >= 520) return 3;
  return 2;
}

class _StatMetric {
  const _StatMetric({
    required this.icon,
    required this.label,
    required this.value,
    this.progress,
  });

  final IconData icon;
  final String label;
  final String value;
  final double? progress;
}

class _PayLine {
  const _PayLine(this.label, this.value);

  final String label;
  final String value;
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.metrics, this.accent});

  final List<_StatMetric> metrics;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _statsColumnCount(constraints.maxWidth);
        final rows = <Widget>[];
        for (var i = 0; i < metrics.length; i += columns) {
          if (i > 0) rows.add(const SizedBox(height: AlmanacSpacing.xs));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) const SizedBox(width: AlmanacSpacing.xs),
                    Expanded(
                      child: i + j < metrics.length
                          ? _MetricTile(metric: metrics[i + j], accent: accent)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.metric, this.accent});

  final _StatMetric metric;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = accent ?? scheme.primary;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: AlmanacRadius.chip,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AlmanacSpacing.sm,
          AlmanacSpacing.sm,
          AlmanacSpacing.sm,
          AlmanacSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(metric.icon, size: 16, color: color),
                const SizedBox(width: AlmanacSpacing.xxs),
                Expanded(
                  child: Text(
                    metric.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AlmanacSpacing.xxs),
            Text(
              metric.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: AlmanacSpacing.xs),
            ClipRRect(
              borderRadius: AlmanacRadius.chip,
              child: LinearProgressIndicator(
                value: (metric.progress ?? 0).clamp(0.0, 1.0),
                minHeight: 4,
                color: metric.progress == null ? Colors.transparent : color,
                backgroundColor: metric.progress == null
                    ? Colors.transparent
                    : scheme.surfaceContainerHighest,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (action != null)
          Flexible(
            fit: FlexFit.loose,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: action,
              ),
            ),
          ),
      ],
    );
  }
}

class _HeroAmount extends StatelessWidget {
  const _HeroAmount({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: AlmanacRadius.chip,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AlmanacSpacing.sm,
          vertical: AlmanacSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: scheme.primary),
        const SizedBox(width: AlmanacSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _PayDetailList extends StatelessWidget {
  const _PayDetailList({required this.lines});

  final List<_PayLine> lines;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) const SizedBox(height: AlmanacSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  lines[i].label,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: AlmanacSpacing.sm),
              Flexible(
                child: Text(
                  lines[i].value,
                  textAlign: TextAlign.end,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.counts, required this.maxCount});

  final List<int> counts;
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    if (counts.isEmpty || maxCount <= 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.byWeeks,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AlmanacSpacing.xs),
        SizedBox(
          height: 52,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < counts.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Tooltip(
                    message: '${i + 1}: ${counts[i]}',
                    child: Column(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: (counts[i] / maxCount).clamp(
                                0.12,
                                1,
                              ),
                              widthFactor: 1,
                              alignment: Alignment.bottomCenter,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(
                                    alpha: 0.22 + 0.55 * (counts[i] / maxCount),
                                  ),
                                  borderRadius: AlmanacRadius.control,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${counts[i]}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.icon,
    required this.label,
    required this.value,
    required this.total,
    required this.color,
    this.countText,
  });

  final IconData icon;
  final String label;
  final int value;
  final int total;
  final Color color;
  final String? countText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ratio = total == 0 ? 0.0 : value / total;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: AlmanacSpacing.xs),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium,
              ),
            ),
            Text(
              countText ?? '$value',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: AlmanacRadius.chip,
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 6,
            color: color,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class _SavingsGoalStats extends StatelessWidget {
  const _SavingsGoalStats({required this.plan, required this.l10n});

  final SavingsPlanSummary plan;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final goal = plan.goal;
    final surplus = plan.surplusAfterBudget;
    final metrics = <_StatMetric>[
      _StatMetric(
        icon: Icons.savings_outlined,
        label: l10n.savingsGoalStatMonthly(
          formatMoney(plan.monthlySavingsNeeded),
        ),
        value: plan.isOverdue
            ? l10n.savingsGoalOverdueHint
            : l10n.savingsGoalDaysLeft(plan.daysRemaining),
      ),
    ];

    if (plan.monthlyLivingExpenses > 0) {
      metrics.add(
        _StatMetric(
          icon: Icons.receipt_long_outlined,
          label: l10n.savingsGoalStatBudget(
            formatMoney(plan.totalMonthlyBudget),
          ),
          value: formatMoney(plan.monthlyLivingExpenses),
        ),
      );
    }

    if (surplus != null) {
      metrics.add(
        _StatMetric(
          icon: surplus >= 0
              ? Icons.trending_up_outlined
              : Icons.trending_down_outlined,
          label: surplus >= 0
              ? l10n.savingsGoalStatSurplus('')
              : l10n.savingsGoalStatDeficit(''),
          value: surplus >= 0
              ? '+${formatMoney(surplus)}'
              : '−${formatMoney(surplus.abs())}',
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${goal.title} · ${formatMoney(goal.targetAmount)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: Color(goal.effectiveColorValue),
          ),
        ),
        const SizedBox(height: AlmanacSpacing.xs),
        _MetricGrid(metrics: metrics, accent: Color(goal.effectiveColorValue)),
      ],
    );
  }
}
