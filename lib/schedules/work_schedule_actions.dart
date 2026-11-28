part of 'work_schedule_sheet.dart';

mixin _WorkScheduleActions on ConsumerState<WorkScheduleSheet> {
  var _formOpen = false;
  CyclicWorkSchedule? _formExisting;

  void _reload() => setState(() {});

  void _closeScheduleForm() {
    setState(() {
      _formOpen = false;
      _formExisting = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFormOpenChanged?.call(false, editing: false);
    });
  }

  Future<void> _persistSchedule(
    ContextProfile profile,
    CyclicWorkSchedule? existing,
    _ScheduleFormResult result,
  ) async {
    if (result.title.isEmpty) return;
    final scheduleRepo = ref.read(cyclicWorkScheduleRepositoryProvider);
    final schedule = CyclicWorkSchedule(
      id: existing?.id ?? 'sched-${DateTime.now().microsecondsSinceEpoch}',
      profileId: profile.id,
      title: result.title,
      kind: result.kind,
      rrule: result.rrule,
      cycleStartDate: result.cycleStartDate,
      workDays: result.workDays,
      restDays: result.restDays,
      startTime: result.startTime,
      endTime: result.endTime,
      extraIntervals: result.extraIntervals,
      colorValue: result.color.toARGB32(),
      payMode: result.payMode,
      hourlyRate: result.hourlyRate,
      dailyRate: result.dailyRate,
      monthlyRate: result.monthlyRate,
      standardHoursPerShift: result.standardHoursPerShift,
      overtimeMultiplier: result.overtimeMultiplier,
      breakMinutes: result.breakMinutes,
      bonusPercent: result.bonusPercent,
      bonusAmount: result.bonusAmount,
      vatPercent: result.vatPercent,
    );
    if (existing == null) {
      scheduleRepo.add(schedule);
    } else {
      scheduleRepo.update(profileId: profile.id, schedule: schedule);
    }
    ref.read(schedulesVersionProvider.notifier).state++;
  }

  Future<void> _deleteSchedule(
    BuildContext context,
    ContextProfile profile,
    CyclicWorkSchedule schedule,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.deleteScheduleTitle,
      message: l10n.deleteScheduleMessage(schedule.title, profile.name),
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.delete,
      destructive: true,
    );

    if (confirmed != true || !context.mounted) return;

    try {
      ref
          .read(cyclicWorkScheduleRepositoryProvider)
          .delete(profileId: profile.id, scheduleId: schedule.id);
      ref
          .read(eventRepositoryProvider)
          .deleteScheduleOverrides(
            profileId: profile.id,
            scheduleId: schedule.id,
          );
      ref.read(schedulesVersionProvider.notifier).state++;
      _reload();
      if (context.mounted) {
        AlmanacFeedback.showSuccess(context, l10n.scheduleDeleted);
      }
    } catch (error) {
      if (context.mounted) {
        AlmanacFeedback.showError(context, l10n.scheduleDeleteFailed(error));
      }
    }
  }

  Future<void> _openScheduleForm(
    BuildContext context,
    ContextProfile profile, {
    CyclicWorkSchedule? existing,
  }) async {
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

    final l10n = AppLocalizations.of(context);
    await showAlmanacSheet<void>(
      context: context,
      placement: widget.placement,
      title: existing != null ? l10n.editScheduleTitle : l10n.newScheduleTitle,
      size: AlmanacPanelSize.cover,
      scrollable: true,
      child: _ScheduleFormDialog(
        existing: existing,
        onPersist: (result) => _persistSchedule(profile, existing, result),
      ),
    );
    _reload();
  }

  Future<void> _editSchedule(
    BuildContext context,
    ContextProfile profile,
    CyclicWorkSchedule schedule,
  ) {
    return _openScheduleForm(context, profile, existing: schedule);
  }
}
