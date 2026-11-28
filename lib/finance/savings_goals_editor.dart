part of 'savings_goals_sheet.dart';

class _SavingsGoalFormResult {
  const _SavingsGoalFormResult({
    required this.title,
    required this.targetAmount,
    required this.targetDate,
    this.note,
    required this.monthlyLivingExpenses,
    required this.savedAmount,
    required this.colorValue,
    required this.payRhythm,
    required this.payday1Day,
    required this.payday2Day,
    required this.advanceShare,
    required this.cushionMonths,
  });

  final String title;
  final double targetAmount;
  final DateTime targetDate;
  final String? note;
  final double monthlyLivingExpenses;
  final double savedAmount;
  final int colorValue;
  final SavingsPayRhythm payRhythm;
  final int payday1Day;
  final int payday2Day;
  final double advanceShare;
  final int cushionMonths;
}

class _SavingsGoalFormDialog extends StatefulWidget {
  const _SavingsGoalFormDialog({
    super.key,
    this.existing,
    required this.onPersist,
    this.embedded = false,
    this.onClose,
  });

  final SavingsGoal? existing;
  final Future<void> Function(_SavingsGoalFormResult result) onPersist;
  final bool embedded;
  final VoidCallback? onClose;

  @override
  State<_SavingsGoalFormDialog> createState() => _SavingsGoalFormDialogState();
}

class _SavingsGoalFormDialogState extends State<_SavingsGoalFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late final TextEditingController _livingController;
  late final TextEditingController _savedController;
  late final TextEditingController _payday1Controller;
  late final TextEditingController _payday2Controller;
  late final TextEditingController _advanceShareController;
  late DateTime _targetDate;
  late int _colorValue;
  late SavingsPayRhythm _payRhythm;
  late int _cushionMonths;
  late bool _showMoreOptions;
  String? _error;
  bool _isSaving = false;

  static const _gap = AlmanacSpacing.xs;
  static const _decimalKeyboard = TextInputType.numberWithOptions(
    decimal: true,
  );

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _amountController = TextEditingController(
      text: existing?.targetAmount.toString() ?? '',
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
    _livingController = TextEditingController(
      text: existing == null || existing.monthlyLivingExpenses == 0
          ? ''
          : existing.monthlyLivingExpenses.toString(),
    );
    _savedController = TextEditingController(
      text: existing == null || existing.savedAmount == 0
          ? ''
          : existing.savedAmount.toString(),
    );
    _payRhythm = existing?.payRhythm ?? SavingsPayRhythm.advanceAndSalary;
    _payday1Controller = TextEditingController(
      text: '${existing?.payday1Day ?? defaultSavingsPayday1Day}',
    );
    _payday2Controller = TextEditingController(
      text: '${existing?.payday2Day ?? defaultSavingsPayday2Day}',
    );
    final sharePercent =
        ((existing?.advanceShare ?? defaultSavingsAdvanceShare) * 100).round();
    _advanceShareController = TextEditingController(text: '$sharePercent');
    _cushionMonths = existing?.cushionMonths ?? 3;
    _targetDate =
        existing?.targetDate ?? DateTime.now().add(const Duration(days: 180));
    _colorValue = existing?.effectiveColorValue ?? defaultSavingsGoalColorValue;
    _showMoreOptions =
        existing != null &&
        (existing.monthlyLivingExpenses > 0 ||
            existing.payRhythm != SavingsPayRhythm.monthly ||
            existing.cushionMonths > 0 ||
            existing.payday1Day != defaultSavingsPayday1Day ||
            existing.payday2Day != defaultSavingsPayday2Day ||
            (existing.advanceShare - defaultSavingsAdvanceShare).abs() > 0.001);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    _livingController.dispose();
    _savedController.dispose();
    _payday1Controller.dispose();
    _payday2Controller.dispose();
    _advanceShareController.dispose();
    super.dispose();
  }

  int get _payday1Day => clampSavingsPaydayDay(
    int.tryParse(_payday1Controller.text) ?? defaultSavingsPayday1Day,
  );

  int get _payday2Day => clampSavingsPaydayDay(
    int.tryParse(_payday2Controller.text) ?? defaultSavingsPayday2Day,
  );

  double get _advanceShare => clampSavingsAdvanceShare(
    (double.tryParse(_advanceShareController.text.replaceAll(',', '.')) ??
            defaultSavingsAdvanceShare * 100) /
        100,
  );

  SavingsGoal _draftGoal() {
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;
    final living =
        double.tryParse(_livingController.text.replaceAll(',', '.')) ?? 0;
    final saved =
        double.tryParse(_savedController.text.replaceAll(',', '.')) ?? 0;
    return SavingsGoal(
      id: 'preview',
      profileId: 'preview',
      title: _titleController.text.trim(),
      targetAmount: amount,
      targetDate: _targetDate,
      note: _noteController.text.trim(),
      monthlyLivingExpenses: living,
      savedAmount: saved,
      createdAt: DateTime.now(),
      colorValue: _colorValue,
      payRhythm: _payRhythm,
      payday1Day: _payday1Day,
      payday2Day: _payday2Day,
      advanceShare: _advanceShare,
      cushionMonths: _cushionMonths,
    );
  }

  SavingsPlanSummary? get _preview {
    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) return null;
    return computeSavingsPlan(goal: _draftGoal());
  }

  Future<void> _pickDate() async {
    final picked = await showAlmanacDatePicker(
      context: context,
      initialDate: _targetDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 30)),
    );
    if (picked == null) return;
    setState(() => _targetDate = picked);
  }

  Future<void> submit() => _submit();

  Future<void> _submit() async {
    if (_isSaving) return;

    final l10n = AppLocalizations.of(context);
    final title = _titleController.text.trim();
    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));
    final living =
        double.tryParse(_livingController.text.replaceAll(',', '.')) ?? 0;
    final saved =
        double.tryParse(_savedController.text.replaceAll(',', '.')) ?? 0;
    final note = _noteController.text.trim();

    if (title.isEmpty) {
      setState(() => _error = l10n.savingsGoalTitleRequired);
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = l10n.savingsGoalAmountRequired);
      return;
    }
    if (living < 0) {
      setState(() => _error = l10n.savingsGoalLivingInvalid);
      return;
    }
    if (saved < 0) {
      setState(() => _error = l10n.savingsGoalLivingInvalid);
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await widget.onPersist(
        _SavingsGoalFormResult(
          title: title,
          targetAmount: amount,
          targetDate: DateTime(
            _targetDate.year,
            _targetDate.month,
            _targetDate.day,
          ),
          note: note.isEmpty ? null : note,
          monthlyLivingExpenses: living,
          savedAmount: saved,
          colorValue: _colorValue,
          payRhythm: _payRhythm,
          payday1Day: _payday1Day,
          payday2Day: _payday2Day,
          advanceShare: _advanceShare,
          cushionMonths: clampSavingsCushionMonths(_cushionMonths),
        ),
      );
      if (!mounted) return;
      if (widget.embedded) {
        widget.onClose?.call();
      } else {
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = l10n.saveFailed(error);
        });
      }
    }
  }

  Widget _formFields(AppLocalizations l10n) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final preview = _preview;
    final fields = <Widget>[
      EventFormTextField(
        controller: _titleController,
        labelText: l10n.savingsGoalTitleLabel,
        hintText: l10n.addEntryTitleHint,
        autofocus: widget.existing == null,
        onChanged: (_) => setState(() {}),
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: EventFormTextField(
              controller: _savedController,
              labelText: l10n.savingsGoalSavedLabel,
              keyboardType: _decimalKeyboard,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: AlmanacSpacing.xs),
          Expanded(
            child: EventFormTextField(
              controller: _amountController,
              labelText: l10n.savingsGoalAmountLabel,
              keyboardType: _decimalKeyboard,
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
      EventFormDateTimeRow(
        dateLabel: l10n.savingsGoalDateLabel,
        date: _targetDate,
        onDateTap: _pickDate,
      ),
      EventFormTextField(
        controller: _noteController,
        labelText: l10n.savingsGoalNoteLabel,
        hintText: l10n.savingsGoalNoteHint,
        alignLabelWithHint: true,
        minLines: 2,
        maxLines: 4,
      ),
      EventColorSection(
        compact: true,
        color: Color(_colorValue),
        onChanged: (color) => setState(() => _colorValue = color.toARGB32()),
      ),
      EventMoreOptionsButton(
        expanded: _showMoreOptions,
        onPressed: () => setState(() => _showMoreOptions = !_showMoreOptions),
      ),
      if (_showMoreOptions) ..._moreFields(l10n),
      if (preview != null) ..._previewLines(l10n, preview, muted),
      if (_error != null)
        Text(
          _error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < fields.length; i++) ...[
          if (i > 0) const SizedBox(height: _gap),
          fields[i],
        ],
      ],
    );
  }

  List<Widget> _moreFields(AppLocalizations l10n) {
    return [
      EventFormTextField(
        controller: _livingController,
        labelText: l10n.savingsGoalLivingLabel,
        helperText: l10n.savingsGoalLivingHint,
        helperMaxLines: 3,
        keyboardType: _decimalKeyboard,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
        onChanged: (_) => setState(() {}),
      ),
      EventFormDropdownField<SavingsPayRhythm>(
        value: _payRhythm,
        labelText: l10n.savingsPayRhythmField,
        items: [
          for (final rhythm in SavingsPayRhythm.values)
            DropdownMenuItem(
              value: rhythm,
              child: Text(l10n.savingsPayRhythmLabel(rhythm)),
            ),
        ],
        onChanged: (value) {
          if (value == null) return;
          setState(() => _payRhythm = value);
        },
      ),
      if (_payRhythm == SavingsPayRhythm.monthly)
        EventFormTextField(
          controller: _payday1Controller,
          labelText: l10n.savingsPaydayDayLabel,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
        )
      else ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: EventFormTextField(
                controller: _payday1Controller,
                labelText: l10n.savingsAdvanceDayLabel,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: AlmanacSpacing.xs),
            Expanded(
              child: EventFormTextField(
                controller: _payday2Controller,
                labelText: l10n.savingsSalaryDayLabel,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        EventFormTextField(
          controller: _advanceShareController,
          labelText: l10n.savingsAdvanceShareLabel,
          helperText: l10n.savingsAdvanceShareHint,
          helperMaxLines: 2,
          keyboardType: _decimalKeyboard,
          onChanged: (_) => setState(() {}),
        ),
      ],
      EventFormDropdownField<int>(
        value: clampSavingsCushionMonths(_cushionMonths),
        labelText: l10n.savingsCushionLabel,
        items: [
          DropdownMenuItem(value: 0, child: Text(l10n.savingsCushionNone)),
          DropdownMenuItem(value: 3, child: Text(l10n.savingsCushionMonths(3))),
          DropdownMenuItem(value: 6, child: Text(l10n.savingsCushionMonths(6))),
        ],
        onChanged: (value) {
          if (value == null) return;
          setState(() => _cushionMonths = value);
        },
      ),
      Text(
        l10n.savingsCushionHint,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ];
  }

  List<Widget> _previewLines(
    AppLocalizations l10n,
    SavingsPlanSummary preview,
    TextStyle? muted,
  ) {
    final lines = <Widget>[
      Text(
        preview.isOverdue
            ? l10n.savingsGoalOverdueHint
            : l10n.savingsGoalDaysLeft(preview.daysRemaining),
        style: preview.isOverdue
            ? Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              )
            : muted,
      ),
      Text(
        l10n.savingsGoalRemaining(formatMoney(preview.remainingAmount)),
        style: muted,
      ),
    ];
    if (!preview.isOverdue &&
        preview.remainingAmount > 0 &&
        preview.remainingPaydays == 0) {
      lines.add(
        Text(
          l10n.savingsGoalNoPaydayLeft,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      );
    } else if (preview.remainingPaydays > 0) {
      lines.add(
        Text(
          l10n.savingsGoalPaydaysLeft(preview.remainingPaydays),
          style: muted,
        ),
      );
    }
    if (preview.advanceContribution > 0 || preview.salaryContribution > 0) {
      lines.add(
        Text(
          l10n.savingsGoalAdvancePayment(
            formatMoney(preview.advanceContribution),
          ),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
      lines.add(
        Text(
          l10n.savingsGoalSalaryPayment(
            formatMoney(preview.salaryContribution),
          ),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
    } else {
      lines.add(
        Text(
          l10n.savingsGoalMonthlyPayment(
            formatMoney(preview.monthlySavingsNeeded),
          ),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
    }
    if (preview.cushionTarget > 0) {
      lines.add(
        Text(
          preview.cushionGap > 0
              ? l10n.savingsGoalCushionGap(
                  formatMoney(preview.cushionTarget),
                  formatMoney(preview.cushionGap),
                )
              : l10n.savingsGoalCushionMet(formatMoney(preview.cushionTarget)),
          style: muted,
        ),
      );
    }
    if (preview.monthlyLivingExpenses > 0) {
      lines.add(
        Text(
          l10n.savingsGoalMonthlyBudget(
            formatMoney(preview.totalMonthlyBudget),
            formatMoney(preview.monthlyLivingExpenses),
          ),
          style: muted,
        ),
      );
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final panel = AlmanacFormPanel(
      actions: widget.embedded ? null : AlmanacDoneButton(onPressed: _submit),
      body: _formFields(l10n),
    );
    if (!widget.embedded) return panel;
    return AlmanacSheetFormHost(
      padding: const EdgeInsets.fromLTRB(
        AlmanacSpacing.sm,
        AlmanacSpacing.sm,
        AlmanacSpacing.sm,
        AlmanacSpacing.md,
      ),
      onScrollNotification: (_) => false,
      child: panel,
    );
  }
}
