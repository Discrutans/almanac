part of 'work_schedule_sheet.dart';

class _ScheduleFormResult {
  const _ScheduleFormResult({
    required this.title,
    required this.kind,
    required this.rrule,
    required this.cycleStartDate,
    required this.workDays,
    required this.restDays,
    required this.startTime,
    required this.endTime,
    required this.color,
    this.payMode = PayRateMode.hourly,
    this.hourlyRate,
    this.dailyRate,
    this.monthlyRate,
    this.standardHoursPerShift = 8,
    this.overtimeMultiplier = 1.5,
    this.breakMinutes = 0,
    this.extraIntervals = const [],
    this.bonusPercent,
    this.bonusAmount,
    this.vatPercent,
  });

  final String title;
  final CyclicScheduleKind kind;
  final String rrule;
  final DateTime? cycleStartDate;
  final int workDays;
  final int restDays;
  final String startTime;
  final String endTime;
  final Color color;
  final PayRateMode payMode;
  final double? hourlyRate;
  final double? dailyRate;
  final double? monthlyRate;
  final double standardHoursPerShift;
  final double overtimeMultiplier;
  final int breakMinutes;
  final List<EventTimeInterval> extraIntervals;
  final double? bonusPercent;
  final double? bonusAmount;
  final double? vatPercent;
}

class _ScheduleFormDialog extends StatefulWidget {
  const _ScheduleFormDialog({
    super.key,
    this.existing,
    required this.onPersist,
    this.embedded = false,
    this.onClose,
  });

  final CyclicWorkSchedule? existing;
  final Future<void> Function(_ScheduleFormResult result) onPersist;
  final bool embedded;
  final VoidCallback? onClose;

  @override
  State<_ScheduleFormDialog> createState() => _ScheduleFormDialogState();
}

class _ScheduleFormDialogState extends State<_ScheduleFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final List<ExtraTimeWindowControllers> _extraWindows;
  late final TextEditingController _customWorkController;
  late final TextEditingController _customRestController;
  late final TextEditingController _hourlyRateController;
  late final TextEditingController _dailyRateController;
  late final TextEditingController _monthlyRateController;
  late final TextEditingController _standardHoursController;
  late final TextEditingController _overtimeMultiplierController;
  late final TextEditingController _breakMinutesController;
  late final TextEditingController _bonusPercentController;
  late final TextEditingController _bonusAmountController;
  late final TextEditingController _vatPercentController;

  late DateTime _cycleStartDate;
  late Color _selectedColor;
  late PayRateMode _payMode;
  String? _error;
  bool _isSaving = false;
  var _defaultTitleApplied = false;
  late bool _showMoreOptions;

  static const _gap = AlmanacSpacing.xs;

  static const _defaultBreakMinutes = 60;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_defaultTitleApplied) return;
    _defaultTitleApplied = true;
    if (widget.existing == null && _titleController.text.isEmpty) {
      _titleController.text = AppLocalizations.of(context).defaultShiftTitle;
    }
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;

    _titleController = TextEditingController(text: existing?.title ?? '');
    _startController = TextEditingController(text: existing?.startTime ?? '');
    _endController = TextEditingController(text: existing?.endTime ?? '');
    _extraWindows = [
      for (final window
          in existing?.extraIntervals ?? const <EventTimeInterval>[])
        ExtraTimeWindowControllers(
          start: window.startTime,
          end: window.endTime,
        ),
    ];
    _customWorkController = TextEditingController(
      text: '${existing?.workDays ?? 2}',
    );
    _customRestController = TextEditingController(
      text: '${existing?.restDays ?? 2}',
    );
    _hourlyRateController = TextEditingController(
      text: existing?.hourlyRate?.toString() ?? '',
    );
    _dailyRateController = TextEditingController(
      text: existing?.dailyRate?.toString() ?? '',
    );
    _monthlyRateController = TextEditingController(
      text: existing?.monthlyRate?.toString() ?? '',
    );
    _standardHoursController = TextEditingController(
      text: '${existing?.standardHoursPerShift ?? 8}',
    );
    _overtimeMultiplierController = TextEditingController(
      text: '${existing?.overtimeMultiplier ?? 1.5}',
    );
    _breakMinutesController = TextEditingController(
      text: '${existing?.breakMinutes ?? _defaultBreakMinutes}',
    );
    _bonusPercentController = TextEditingController(
      text: existing?.bonusPercent?.toString() ?? '',
    );
    _bonusAmountController = TextEditingController(
      text: existing?.bonusAmount?.toString() ?? '',
    );
    _vatPercentController = TextEditingController(
      text: existing?.vatPercent?.toString() ?? '',
    );

    _cycleStartDate = existing?.cycleStartDate ?? DateTime.now();
    _selectedColor = Color(existing?.colorValue ?? Colors.teal.toARGB32());
    _payMode = existing?.payMode ?? PayRateMode.hourly;
    _showMoreOptions =
        existing != null &&
        (existing.hourlyRate != null ||
            existing.dailyRate != null ||
            existing.monthlyRate != null ||
            existing.bonusPercent != null ||
            existing.bonusAmount != null ||
            existing.vatPercent != null);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _startController.dispose();
    _endController.dispose();
    for (final extra in _extraWindows) {
      extra.dispose();
    }
    _customWorkController.dispose();
    _customRestController.dispose();
    _hourlyRateController.dispose();
    _dailyRateController.dispose();
    _monthlyRateController.dispose();
    _standardHoursController.dispose();
    _overtimeMultiplierController.dispose();
    _breakMinutesController.dispose();
    _bonusPercentController.dispose();
    _bonusAmountController.dispose();
    _vatPercentController.dispose();
    super.dispose();
  }

  int get _workDays => int.tryParse(_customWorkController.text) ?? 2;

  int get _restDays => int.tryParse(_customRestController.text) ?? 2;

  int get _shiftHolidayCount {
    final now = DateTime.now();
    return countShiftDaysOnHolidays(
      cycleStartDate: _cycleStartDate,
      workDays: _workDays,
      restDays: _restDays,
      from: now,
      to: now.add(const Duration(days: 90)),
    );
  }

  Future<void> _pickStartDate() async {
    final picked = await showAlmanacDatePicker(
      context: context,
      initialDate: _cycleStartDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: Localizations.localeOf(context),
    );
    if (picked != null) {
      setState(() => _cycleStartDate = picked);
    }
  }

  Widget _formFields(AppLocalizations l10n) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    const decimalKeyboard = TextInputType.numberWithOptions(decimal: true);
    final fields = <Widget>[
      EventFormTextField(
        controller: _titleController,
        labelText: l10n.title,
        hintText: l10n.addEntryTitleHint,
        autofocus: widget.existing == null,
      ),
      EventFormDateTimeRow(
        dateLabel: l10n.cycleStartDateLabel,
        date: _cycleStartDate,
        onDateTap: _pickStartDate,
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: EventFormTextField(
              controller: _customWorkController,
              labelText: l10n.workDaysLabel,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: AlmanacSpacing.xs),
          Expanded(
            child: EventFormTextField(
              controller: _customRestController,
              labelText: l10n.restDaysLabel,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
      Text(l10n.cycleSummary(_workDays, _restDays), style: muted),
      if (_shiftHolidayCount > 0)
        Text(
          l10n.shiftHolidayWarning(_shiftHolidayCount),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      AlmanacTimeRangeFields(
        startController: _startController,
        endController: _endController,
        startLabel: l10n.shiftStartLabel,
        endLabel: l10n.shiftEndLabel,
      ),
      ExtraTimeWindowsEditor(
        extras: _extraWindows,
        onAdd: () =>
            setState(() => _extraWindows.add(ExtraTimeWindowControllers())),
        onRemove: (index) => setState(() {
          _extraWindows.removeAt(index).dispose();
        }),
        startLabel: l10n.shiftStartLabel,
        endLabel: l10n.shiftEndLabel,
      ),
      EventFormTextField(
        controller: _breakMinutesController,
        labelText: l10n.breakMinutesLabel,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      ),
      EventColorSection(
        compact: true,
        color: _selectedColor,
        onChanged: (color) => setState(() => _selectedColor = color),
      ),
      EventMoreOptionsButton(
        expanded: _showMoreOptions,
        onPressed: () => setState(() => _showMoreOptions = !_showMoreOptions),
      ),
      if (_showMoreOptions) ..._payFields(l10n, muted, decimalKeyboard),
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

  List<Widget> _payFields(
    AppLocalizations l10n,
    TextStyle? muted,
    TextInputType decimalKeyboard,
  ) {
    return [
      EventFormDropdownField<PayRateMode>(
        value: _payMode,
        labelText: l10n.payRateType,
        items: [
          for (final mode in PayRateMode.values)
            DropdownMenuItem(value: mode, child: Text(l10n.payRateLabel(mode))),
        ],
        onChanged: (value) {
          if (value == null) return;
          setState(() => _payMode = value);
        },
      ),
      if (_payMode == PayRateMode.hourly)
        EventFormTextField(
          controller: _hourlyRateController,
          labelText: l10n.hourlyRateLabel,
          keyboardType: decimalKeyboard,
        ),
      if (_payMode == PayRateMode.daily) ...[
        EventFormTextField(
          controller: _dailyRateController,
          labelText: l10n.dailyRateLabel,
          keyboardType: decimalKeyboard,
        ),
        EventFormTextField(
          controller: _hourlyRateController,
          labelText: l10n.overtimeHourlyRateLabel,
          keyboardType: decimalKeyboard,
        ),
      ],
      if (_payMode == PayRateMode.monthly)
        EventFormTextField(
          controller: _monthlyRateController,
          labelText: l10n.monthlyRateLabel,
          keyboardType: decimalKeyboard,
        ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: EventFormTextField(
              controller: _standardHoursController,
              labelText: l10n.standardHoursLabel,
              keyboardType: decimalKeyboard,
            ),
          ),
          const SizedBox(width: AlmanacSpacing.xs),
          Expanded(
            child: EventFormTextField(
              controller: _overtimeMultiplierController,
              labelText: l10n.overtimeMultiplierLabel,
              keyboardType: decimalKeyboard,
            ),
          ),
        ],
      ),
      Text(l10n.overtimeMultiplierHint, style: muted),
      EventFormTextField(
        controller: _bonusAmountController,
        labelText: l10n.bonusAmountLabel,
        helperText: l10n.bonusAmountHint,
        helperMaxLines: 2,
        keyboardType: decimalKeyboard,
      ),
      EventFormTextField(
        controller: _bonusPercentController,
        labelText: l10n.bonusPercentLabel,
        helperText: l10n.bonusPercentHint,
        helperMaxLines: 2,
        keyboardType: decimalKeyboard,
      ),
      EventFormTextField(
        controller: _vatPercentController,
        labelText: l10n.vatPercentLabel,
        helperText: l10n.vatPercentHint,
        helperMaxLines: 2,
        keyboardType: decimalKeyboard,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final panel = AlmanacFormPanel(
      body: _formFields(l10n),
      actions: widget.embedded
          ? null
          : KeyedSubtree(
              key: WorkScheduleSheet.formDoneButtonKey,
              child: AlmanacDoneButton(onPressed: _submit),
            ),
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

  Future<void> submit() => _submit();

  Future<void> _submit() async {
    if (_isSaving) return;

    if (_workDays <= 0 || _restDays <= 0) {
      setState(() => _error = AppLocalizations.of(context).invalidShiftDays);
      return;
    }

    final start = parseAlmanacTime(_startController.text);
    final end = parseAlmanacTime(_endController.text);
    if (start == null || end == null || !end.isAfter(start)) {
      setState(() => _error = AppLocalizations.of(context).invalidTime);
      return;
    }

    final result = _ScheduleFormResult(
      title: _titleController.text.trim(),
      kind: CyclicScheduleKind.shiftCycle,
      rrule: '',
      cycleStartDate: DateTime(
        _cycleStartDate.year,
        _cycleStartDate.month,
        _cycleStartDate.day,
      ),
      workDays: _workDays,
      restDays: _restDays,
      startTime: formatAlmanacTime(start),
      endTime: formatAlmanacTime(end),
      extraIntervals: extraIntervalsFromControllers(_extraWindows),
      color: _selectedColor,
      payMode: _payMode,
      hourlyRate: double.tryParse(
        _hourlyRateController.text.replaceAll(',', '.'),
      ),
      dailyRate: double.tryParse(
        _dailyRateController.text.replaceAll(',', '.'),
      ),
      monthlyRate: double.tryParse(
        _monthlyRateController.text.replaceAll(',', '.'),
      ),
      standardHoursPerShift:
          double.tryParse(_standardHoursController.text.replaceAll(',', '.')) ??
          8,
      overtimeMultiplier:
          double.tryParse(
            _overtimeMultiplierController.text.replaceAll(',', '.'),
          ) ??
          1.5,
      breakMinutes:
          int.tryParse(_breakMinutesController.text) ?? _defaultBreakMinutes,
      bonusPercent: double.tryParse(
        _bonusPercentController.text.replaceAll(',', '.'),
      ),
      bonusAmount: double.tryParse(
        _bonusAmountController.text.replaceAll(',', '.'),
      ),
      vatPercent: double.tryParse(
        _vatPercentController.text.replaceAll(',', '.'),
      ),
    );

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await widget.onPersist(result);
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
          _error = AppLocalizations.of(context).saveFailed(error);
        });
      }
    }
  }
}
