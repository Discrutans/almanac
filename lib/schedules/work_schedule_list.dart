part of 'work_schedule_sheet.dart';

class WorkScheduleSheetState extends ConsumerState<WorkScheduleSheet>
    with _WorkScheduleActions {
  final _formKey = GlobalKey<_ScheduleFormDialogState>();

  bool get isFormOpen => _formOpen;

  Future<void> submitForm() async {
    await _formKey.currentState?.submit();
  }

  void closeForm() {
    if (_formOpen) {
      _closeScheduleForm();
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
    final active = ref.watch(activeProfileNotifierProvider);
    final scheduleRepo = ref.read(cyclicWorkScheduleRepositoryProvider);
    final schedules = scheduleRepo.getForProfile(active.id);
    final l10n = AppLocalizations.of(context);

    if (_formOpen) {
      final form = _ScheduleFormDialog(
        key: _formKey,
        existing: _formExisting,
        embedded: true,
        onClose: closeForm,
        onPersist: (result) => _persistSchedule(active, _formExisting, result),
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
                  ? l10n.editScheduleTitle
                  : l10n.newScheduleTitle,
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
            l10n.scheduleProfileHint(active.name),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AlmanacSpacing.md),
            child: FilledButton.icon(
              key: WorkScheduleSheet.addTileKey,
              onPressed: () => _openScheduleForm(context, active),
              icon: const Icon(Icons.schedule_outlined),
              label: Text(l10n.addSchedule),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AlmanacSpacing.md)),
        if (schedules.isEmpty)
          SliverToBoxAdapter(
            child: AlmanacEmptyState(
              icon: Icons.schedule_outlined,
              message: l10n.noSchedulesHint,
            ),
          )
        else
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < schedules.length; i++) ...[
                  if (i > 0) const SizedBox(height: AlmanacSpacing.xs),
                  _ScheduleListCard(
                    schedule: schedules[i],
                    l10n: l10n,
                    onEdit: () => _editSchedule(context, active, schedules[i]),
                    onDelete: () =>
                        _deleteSchedule(context, active, schedules[i]),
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

class _ScheduleListCard extends StatelessWidget {
  const _ScheduleListCard({
    required this.schedule,
    required this.l10n,
    required this.onEdit,
    required this.onDelete,
  });

  final CyclicWorkSchedule schedule;
  final AppLocalizations l10n;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final color = Color(schedule.colorValue);
    final kind = schedule.isShiftCycle
        ? l10n.shiftKindLabel(schedule.workDays, schedule.restDays)
        : l10n.weekdayKindLabel;
    final pattern = l10n.schedulePatternLabel(
      isShiftCycle: schedule.isShiftCycle,
      workDays: schedule.workDays,
      restDays: schedule.restDays,
      cycleStartDate: schedule.cycleStartDate,
      rrule: schedule.rrule,
    );
    final windows = schedule.timeWindows;
    final rate = _rateLine();

    final fill = Color.alphaBlend(
      color.withValues(alpha: 0.34),
      scheme.surfaceContainerHigh,
    );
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
                      schedule.title,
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
                        for (final window in windows)
                          _ScheduleTimeChip(label: formatTimeInterval(window)),
                      ],
                    ),
                    const SizedBox(height: AlmanacSpacing.xs),
                    Text(
                      '$kind · $pattern',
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
    switch (schedule.payMode) {
      case PayRateMode.hourly:
        final rate = schedule.hourlyRate;
        if (rate == null || rate <= 0) return null;
        return '${l10n.payRateLabel(schedule.payMode)} · ${formatMoney(rate)}/ч';
      case PayRateMode.daily:
        final rate = schedule.dailyRate;
        if (rate == null || rate <= 0) return null;
        return '${l10n.payRateLabel(schedule.payMode)} · ${formatMoney(rate)}';
      case PayRateMode.monthly:
        final rate = schedule.monthlyRate;
        if (rate == null || rate <= 0) return null;
        return '${l10n.payRateLabel(schedule.payMode)} · ${formatMoney(rate)}';
    }
  }
}

class _ScheduleTimeChip extends StatelessWidget {
  const _ScheduleTimeChip({required this.label});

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
