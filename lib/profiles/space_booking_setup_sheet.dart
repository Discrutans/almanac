import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../calendar/event_time_interval.dart';
import '../calendar/widgets/forms/event_form_sections.dart';
import '../cloud/cloud_features.dart';
import '../cloud/firebase_bootstrap.dart';
import '../cloud/memory_space_cloud.dart';
import '../cloud/space_booking_slots.dart';
import '../cloud/space_quota.dart';
import '../cloud/space_types.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_buttons.dart';
import '../core/ui/almanac_dialogs.dart';
import '../core/ui/almanac_empty_state.dart';
import '../core/ui/almanac_feedback.dart';
import '../core/ui/almanac_form_panel.dart';
import '../core/ui/almanac_scroll.dart';
import '../core/ui/almanac_segmented_bar.dart';
import '../core/ui/almanac_sheets.dart';
import '../core/ui/almanac_time_field.dart';
import '../platform/session_types.dart';
import '../state/app_providers.dart';

const _uuid = Uuid();
const _defaultStart = TimeOfDay(hour: 10, minute: 0);

enum BookingSetupTab { service, slots, form }

final bookingSetupWorkspaceRequestProvider = StateProvider<bool>(
  (ref) => false,
);

void requestBookingSetupWorkspace(WidgetRef ref) {
  ref.read(bookingSetupWorkspaceRequestProvider.notifier).state = true;
}

class BookingSetupTabBar extends StatelessWidget {
  const BookingSetupTabBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final BookingSetupTab selected;
  final ValueChanged<BookingSetupTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlmanacSegmentedBar<BookingSetupTab>(
      values: BookingSetupTab.values,
      selected: selected,
      onChanged: onChanged,
      labelOf: (tab) => switch (tab) {
        BookingSetupTab.service => l10n.bookingSetupTabService,
        BookingSetupTab.slots => l10n.bookingSetupTabSlots,
        BookingSetupTab.form => l10n.bookingSetupTabForm,
      },
    );
  }
}

class SpaceBookingSetupSheet extends ConsumerStatefulWidget {
  const SpaceBookingSetupSheet({
    super.key,
    this.embedded = false,
    this.tab = BookingSetupTab.service,
    this.onTabChanged,
    this.onFormOpenChanged,
    this.onSaved,
  });

  final bool embedded;
  final BookingSetupTab tab;
  final ValueChanged<BookingSetupTab>? onTabChanged;
  final void Function(bool open, {required bool editing})? onFormOpenChanged;
  final VoidCallback? onSaved;

  static const addTileKey = ValueKey<String>('booking-setup-add');

  static ValueKey<String> serviceCardKey(String id) =>
      ValueKey<String>('booking-service-$id');

  static Future<void> show(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      placement: AlmanacSheetPlacement.top,
      title: l10n.bookingSetupTitle,
      size: AlmanacPanelSize.cover,
      scrollable: false,
      child: const SpaceBookingSetupSheet(),
    );
  }

  @override
  ConsumerState<SpaceBookingSetupSheet> createState() =>
      SpaceBookingSetupSheetState();
}

class _FormFieldDraft {
  _FormFieldDraft({
    required this.id,
    required this.kind,
    required String label,
    List<String> options = const [],
  }) : label = TextEditingController(text: label),
       options = [
         for (final option in options) TextEditingController(text: option),
       ];

  factory _FormFieldDraft.text({required String id, String label = ''}) {
    return _FormFieldDraft(
      id: id,
      kind: SessionFormFieldKind.text,
      label: label,
    );
  }

  factory _FormFieldDraft.checklist({
    required String id,
    String label = '',
    List<String> options = const [''],
  }) {
    return _FormFieldDraft(
      id: id,
      kind: SessionFormFieldKind.select,
      label: label,
      options: options,
    );
  }

  final String id;
  final SessionFormFieldKind kind;
  final TextEditingController label;
  final List<TextEditingController> options;

  bool get isChecklist => kind == SessionFormFieldKind.select;

  void dispose() {
    label.dispose();
    for (final option in options) {
      option.dispose();
    }
  }
}

class SpaceBookingSetupSheetState
    extends ConsumerState<SpaceBookingSetupSheet> {
  final _title = TextEditingController();
  final _duration = TextEditingController(text: '60');
  final _pause = TextEditingController(text: '0');
  final _capacity = TextEditingController(text: '1');
  final _workDays = TextEditingController(text: '5');
  final _restDays = TextEditingController(text: '2');
  final _starts = <TextEditingController>[
    TextEditingController(text: formatAlmanacTime(_defaultStart)),
  ];
  var _fields = <_FormFieldDraft>[];
  var _cycleStart = DateTime.now();
  var _tab = BookingSetupTab.service;
  String? _serviceId;
  var _formOpen = false;
  SpaceService? _editingService;
  var _busy = false;

  BookingSetupTab get _currentTab => widget.embedded ? widget.tab : _tab;

  bool get isFormOpen => _formOpen;

  bool get isCreateWizard => _formOpen && _editingService == null;

  bool get shouldAdvanceWizard =>
      isCreateWizard && _currentTab != BookingSetupTab.form;

  void setTab(BookingSetupTab tab) => _selectTab(tab);

  Future<void> submitForm() async {
    if (!_formOpen) return;
    await _advanceOrSave();
  }

  void closeForm() {
    if (_formOpen) {
      _closeForm();
      return;
    }
    widget.onFormOpenChanged?.call(false, editing: false);
  }

  void _selectTab(BookingSetupTab tab) {
    if (widget.embedded) {
      widget.onTabChanged?.call(tab);
      return;
    }
    setState(() => _tab = tab);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fields.isNotEmpty) return;
    final l10n = AppLocalizations.of(context);
    _fields = [
      _FormFieldDraft.text(
        id: kSpaceJoinNameFieldId,
        label: l10n.isRu ? 'Имя' : 'Name',
      ),
    ];
  }

  @override
  void dispose() {
    _title.dispose();
    _duration.dispose();
    _pause.dispose();
    _capacity.dispose();
    _workDays.dispose();
    _restDays.dispose();
    for (final start in _starts) {
      start.dispose();
    }
    for (final field in _fields) {
      field.dispose();
    }
    if (_formOpen) {
      widget.onFormOpenChanged?.call(false, editing: false);
    }
    super.dispose();
  }

  int get _durationMinutes {
    final value = int.tryParse(_duration.text.trim()) ?? 60;
    return value.clamp(15, 480);
  }

  int get _pauseMinutes => int.tryParse(_pause.text.trim()) ?? 0;

  bool _canPersistBooking() {
    final cloud = ref.read(spaceCloudProvider);
    return canUseCloudFeature(
      CloudFeature.acceptBooking,
      remoteReady: isRemoteSpaceCloudReady() || cloud is MemorySpaceCloud,
    );
  }

  void _replaceStarts(List<int> starts) {
    for (final controller in _starts) {
      controller.dispose();
    }
    _starts
      ..clear()
      ..addAll([
        for (final minutes in starts)
          TextEditingController(
            text: formatAlmanacTime(_timeFromMinutes(minutes)),
          ),
      ]);
    if (_starts.isEmpty) {
      _starts.add(
        TextEditingController(text: formatAlmanacTime(_defaultStart)),
      );
    }
  }

  void _replaceFields(List<SessionFormField> fields, String defaultName) {
    for (final field in _fields) {
      field.dispose();
    }
    if (fields.isEmpty) {
      _fields = [
        _FormFieldDraft.text(id: kSpaceJoinNameFieldId, label: defaultName),
      ];
      return;
    }
    _fields = [
      for (final field in fields)
        _FormFieldDraft(
          id: field.id,
          kind: field.isSelect
              ? SessionFormFieldKind.select
              : SessionFormFieldKind.text,
          label: field.label,
          options: field.isSelect
              ? (field.options.isEmpty ? const [''] : field.options)
              : const [],
        ),
    ];
  }

  void _loadDraft(
    SpaceService? existing, {
    List<SpaceWorkWindow> windows = const [],
  }) {
    final l10n = AppLocalizations.of(context);
    final defaultName = l10n.isRu ? 'Имя' : 'Name';
    _serviceId = existing?.id;
    if (existing == null) {
      _title.clear();
      _duration.text = '60';
      _pause.text = '0';
      _capacity.text = '1';
      _workDays.text = '5';
      _restDays.text = '2';
      _cycleStart = spaceWindowDayKey(DateTime.now());
      final starts = uniqueBookingSlotStarts(windows);
      _replaceStarts(starts.isEmpty ? const [10 * 60] : starts);
      _replaceFields(const [], defaultName);
      return;
    }
    _title.text = existing.title;
    _duration.text = '${existing.durationMinutes}';
    _pause.text = '${existing.pauseMinutes}';
    _capacity.text = '${bookingSlotCapacityOf(existing)}';
    if (existing.hasCycle) {
      _cycleStart = spaceWindowDayKey(existing.cycleStartDate!);
      _workDays.text = '${existing.workDays}';
      _restDays.text = '${existing.restDays}';
    } else {
      _cycleStart = spaceWindowDayKey(DateTime.now());
      _workDays.text = '5';
      _restDays.text = '2';
    }
    final starts = existing.usesSlotStarts
        ? existing.slotStarts
        : uniqueBookingSlotStarts(windows);
    _replaceStarts(starts.isEmpty ? const [10 * 60] : starts);
    _replaceFields(existing.formFields, defaultName);
  }

  void _openForm({SpaceService? existing}) {
    final profileId = ref.read(activeProfileIdProvider);
    final windows =
        ref.read(spaceWindowsProvider(profileId)).asData?.value ?? const [];
    setState(() {
      _busy = false;
      _formOpen = true;
      _editingService = existing;
      _tab = BookingSetupTab.service;
      _loadDraft(existing, windows: windows);
    });
    if (widget.embedded) {
      widget.onTabChanged?.call(BookingSetupTab.service);
    }
    final editing = existing != null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFormOpenChanged?.call(true, editing: editing);
    });
  }

  void _closeForm() {
    setState(() {
      _formOpen = false;
      _editingService = null;
      _busy = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFormOpenChanged?.call(false, editing: false);
    });
  }

  TimeOfDay _timeFromMinutes(int minutes) {
    final clamped = minutes.clamp(0, 24 * 60 - 1);
    return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
  }

  int? _minutesOf(TextEditingController controller) {
    final time = parseAlmanacTime(controller.text);
    if (time == null) return null;
    return time.hour * 60 + time.minute;
  }

  Future<void> _pickCycleStart() async {
    final picked = await showAlmanacDatePicker(
      context: context,
      initialDate: _cycleStart,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: Localizations.localeOf(context),
    );
    if (picked == null || !mounted) return;
    setState(() => _cycleStart = spaceWindowDayKey(picked));
  }

  void _addStart() {
    final last = _minutesOf(_starts.last) ?? 10 * 60;
    final next = last + _durationMinutes + _pauseMinutes.clamp(0, 24 * 60);
    final clamped = next.clamp(0, 24 * 60 - 1);
    setState(() {
      _starts.add(
        TextEditingController(
          text: formatAlmanacTime(_timeFromMinutes(clamped)),
        ),
      );
    });
  }

  void _removeStart(int index) {
    if (_starts.length <= 1) return;
    setState(() {
      _starts.removeAt(index).dispose();
    });
  }

  void _addTextField() {
    setState(() {
      _fields.add(_FormFieldDraft.text(id: 'field_${_uuid.v4()}', label: ''));
    });
  }

  void _addChecklistField() {
    setState(() {
      _fields.add(
        _FormFieldDraft.checklist(id: 'field_${_uuid.v4()}', label: ''),
      );
    });
  }

  void _removeField(int index) {
    if (_fields.length <= 1) return;
    setState(() {
      _fields.removeAt(index).dispose();
    });
  }

  List<int>? _parsedStarts(AppLocalizations l10n) {
    final starts = <int>[];
    for (final controller in _starts) {
      final minutes = _minutesOf(controller);
      if (minutes == null) {
        AlmanacFeedback.showError(context, l10n.bookingNeedFillWindow);
        return null;
      }
      starts.add(minutes);
    }
    if (starts.isEmpty) {
      AlmanacFeedback.showError(context, l10n.bookingNeedFillWindow);
      return null;
    }
    if (bookingStartsOverlap(
      starts: starts,
      durationMinutes: _durationMinutes,
    )) {
      AlmanacFeedback.showError(context, l10n.bookingStartsOverlap);
      return null;
    }
    return starts;
  }

  List<SessionFormField> _parsedFormFields() {
    final fields = <SessionFormField>[];
    for (final draft in _fields) {
      final label = draft.label.text.trim();
      if (label.isEmpty) continue;
      if (draft.isChecklist) {
        final options = [
          for (final option in draft.options)
            if (option.text.trim().isNotEmpty) option.text.trim(),
        ];
        if (options.isEmpty) continue;
        fields.add(
          SessionFormField(
            id: draft.id,
            label: label,
            kind: SessionFormFieldKind.select,
            options: options,
          ),
        );
      } else {
        fields.add(
          SessionFormField(
            id: draft.id,
            label: label,
            kind: SessionFormFieldKind.text,
          ),
        );
      }
    }
    if (fields.isEmpty) {
      fields.add(
        SessionFormField(
          id: kSpaceJoinNameFieldId,
          label: AppLocalizations.of(context).isRu ? 'Имя' : 'Name',
        ),
      );
    }
    return fields;
  }

  bool _validateServiceStep(AppLocalizations l10n) {
    if (_title.text.trim().isEmpty) {
      AlmanacFeedback.showError(context, l10n.bookingNeedTitle);
      return false;
    }
    final workDays = int.tryParse(_workDays.text.trim()) ?? 0;
    final restDays = int.tryParse(_restDays.text.trim()) ?? 0;
    if (workDays <= 0 || restDays <= 0) {
      AlmanacFeedback.showError(context, l10n.invalidShiftDays);
      return false;
    }
    return true;
  }

  Future<void> _advanceOrSave() async {
    if (!_formOpen || _busy) return;
    final l10n = AppLocalizations.of(context);
    if (_editingService == null) {
      switch (_currentTab) {
        case BookingSetupTab.service:
          if (!_validateServiceStep(l10n)) return;
          _selectTab(BookingSetupTab.slots);
          return;
        case BookingSetupTab.slots:
          if (_parsedStarts(l10n) == null) return;
          _selectTab(BookingSetupTab.form);
          return;
        case BookingSetupTab.form:
          break;
      }
    }
    await _save();
  }

  Future<void> _save() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    if (!_canPersistBooking()) {
      AlmanacFeedback.showError(context, l10n.spaceCloudUnavailable);
      return;
    }
    if (!_validateServiceStep(l10n)) {
      _selectTab(BookingSetupTab.service);
      return;
    }
    final starts = _parsedStarts(l10n);
    if (starts == null) {
      _selectTab(BookingSetupTab.slots);
      return;
    }
    final workDays = int.tryParse(_workDays.text.trim()) ?? 0;
    final restDays = int.tryParse(_restDays.text.trim()) ?? 0;
    final profile = ref.read(contextProfilesProvider).active;
    final cloud = ref.read(spaceCloudProvider);
    final id = _serviceId ?? _uuid.v4();
    final next = SpaceService(
      id: id,
      title: _title.text.trim().isEmpty
          ? l10n.bookingServiceAction
          : _title.text.trim(),
      durationMinutes: _durationMinutes,
      pauseMinutes: _pauseMinutes.clamp(0, 24 * 60),
      slotCapacity: (int.tryParse(_capacity.text.trim()) ?? 1).clamp(1, 99),
      cycleStartDate: spaceWindowDayKey(_cycleStart),
      workDays: workDays,
      restDays: restDays,
      slotStarts: starts,
      formFields: _parsedFormFields(),
    );
    setState(() => _busy = true);
    try {
      final existing =
          ref.read(spaceServicesProvider(profile.id)).asData?.value ??
          await cloud.services(profile.id);
      final services = [
        for (final item in existing)
          if (item.id == id) next else item,
      ];
      if (!services.any((item) => item.id == id)) {
        services.add(next);
      }
      await cloud.setServices(profile.id, services);
      await cloud.setWorkWindows(profile.id, const []);
      ref.invalidate(spaceServicesProvider(profile.id));
      ref.invalidate(spaceWindowsProvider(profile.id));
      if (!mounted) return;
      _closeForm();
      widget.onSaved?.call();
    } catch (error) {
      if (!mounted) return;
      if (isSpaceQuotaError(error)) {
        ref.read(spaceQuotaNoticeProvider.notifier).state = true;
        AlmanacFeedback.showError(context, l10n.spaceCloudFull);
        return;
      }
      AlmanacFeedback.showError(context, error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteService(SpaceService service) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final profile = ref.read(contextProfilesProvider).active;
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.deleteBookingServiceTitle,
      message: l10n.deleteBookingServiceMessage(service.title, profile.name),
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    if (!_canPersistBooking()) {
      AlmanacFeedback.showError(context, l10n.spaceCloudUnavailable);
      return;
    }
    setState(() => _busy = true);
    try {
      final cloud = ref.read(spaceCloudProvider);
      final existing =
          ref.read(spaceServicesProvider(profile.id)).asData?.value ??
          await cloud.services(profile.id);
      await cloud.setServices(profile.id, [
        for (final item in existing)
          if (item.id != service.id) item,
      ]);
      ref.invalidate(spaceServicesProvider(profile.id));
      if (!mounted) return;
      AlmanacFeedback.showSuccess(context, l10n.bookingServiceDeleted);
    } catch (error) {
      if (!mounted) return;
      AlmanacFeedback.showError(
        context,
        l10n.bookingServiceDeleteFailed(error),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _endLabel(int index) {
    final start = _minutesOf(_starts[index]);
    if (start == null) return '—';
    final end = start + _durationMinutes;
    if (end >= 24 * 60) {
      return formatAlmanacTime(
        _timeFromMinutes((end - 1).clamp(0, 24 * 60 - 1)),
      );
    }
    return formatAlmanacTime(_timeFromMinutes(end % (24 * 60)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profileId = ref.watch(activeProfileIdProvider);
    final servicesAsync = ref.watch(spaceServicesProvider(profileId));
    ref.watch(spaceWindowsProvider(profileId));
    if (_formOpen) return _formBody(l10n);
    return _listBody(l10n, servicesAsync);
  }

  Widget _formBody(AppLocalizations l10n) {
    final tabBody = switch (_currentTab) {
      BookingSetupTab.service => _serviceTab(l10n),
      BookingSetupTab.slots => _slotsTab(l10n),
      BookingSetupTab.form => _formTab(l10n),
    };
    final scrolled = SingleChildScrollView(
      physics: AlmanacScroll.sheetPhysics(context),
      child: tabBody,
    );
    if (widget.embedded) {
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
              _editingService != null
                  ? l10n.editBookingServiceTitle
                  : l10n.newBookingServiceTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AlmanacSpacing.sm,
                0,
                AlmanacSpacing.sm,
                AlmanacSpacing.md,
              ),
              child: scrolled,
            ),
          ),
        ],
      );
    }
    return AlmanacFormPanel(
      actions: AlmanacDoneButton(
        onPressed: () {
          _advanceOrSave();
        },
        label: shouldAdvanceWizard ? l10n.next : l10n.done,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BookingSetupTabBar(selected: _currentTab, onChanged: _selectTab),
          const SizedBox(height: AlmanacSpacing.sm),
          Expanded(child: scrolled),
        ],
      ),
    );
  }

  Widget _listBody(
    AppLocalizations l10n,
    AsyncValue<List<SpaceService>> servicesAsync,
  ) {
    final profile = ref.watch(contextProfilesProvider).active;
    final body = AlmanacSheetPrimaryScroll(
      slivers: [
        SliverToBoxAdapter(
          child: Text(
            l10n.bookingServicesProfileHint(profile.name),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AlmanacSpacing.md),
            child: FilledButton.icon(
              key: SpaceBookingSetupSheet.addTileKey,
              onPressed: _busy ? null : () => _openForm(),
              icon: const Icon(Icons.event_available_outlined),
              label: Text(l10n.addBookingService),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AlmanacSpacing.md)),
        ...servicesAsync.when(
          data: (services) {
            if (services.isEmpty) {
              return [
                SliverToBoxAdapter(
                  child: AlmanacEmptyState(
                    icon: Icons.event_available_outlined,
                    message: l10n.noBookingServicesHint,
                  ),
                ),
              ];
            }
            return [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < services.length; i++) ...[
                      if (i > 0) const SizedBox(height: AlmanacSpacing.xs),
                      _ServiceListCard(
                        service: services[i],
                        l10n: l10n,
                        onEdit: () => _openForm(existing: services[i]),
                        onDelete: () => _deleteService(services[i]),
                      ),
                    ],
                  ],
                ),
              ),
            ];
          },
          loading: () => const [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: AlmanacSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          ],
          error: (error, _) => [
            SliverToBoxAdapter(child: Text(error.toString())),
          ],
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

  Widget _serviceTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EventFormTextField(
          controller: _title,
          labelText: l10n.bookingTitleQuestion,
          hintText: l10n.bookingTitleHint,
        ),
        const SizedBox(height: AlmanacSpacing.sm),
        EventFormTextField(
          controller: _duration,
          labelText: l10n.bookingDurationMinutesLabel,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AlmanacSpacing.sm),
        EventFormDateTimeRow(
          dateLabel: l10n.cycleStartDateLabel,
          date: _cycleStart,
          onDateTap: _pickCycleStart,
        ),
        const SizedBox(height: AlmanacSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: EventFormTextField(
                controller: _workDays,
                labelText: l10n.workDaysLabel,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: AlmanacSpacing.xs),
            Expanded(
              child: EventFormTextField(
                controller: _restDays,
                labelText: l10n.restDaysLabel,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: AlmanacSpacing.xs),
        Text(
          l10n.cycleSummary(
            int.tryParse(_workDays.text.trim()) ?? 0,
            int.tryParse(_restDays.text.trim()) ?? 0,
          ),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: context.almanacColors.muted),
        ),
        const SizedBox(height: AlmanacSpacing.sm),
        EventFormTextField(
          controller: _capacity,
          labelText: l10n.bookingSlotCapacity,
          helperText: l10n.bookingSlotCapacityHint,
          helperMaxLines: 3,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
      ],
    );
  }

  Widget _slotsTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EventFormTextField(
          controller: _pause,
          labelText: l10n.bookingPauseLabel,
          helperText: l10n.bookingPauseHint,
          helperMaxLines: 3,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        const SizedBox(height: AlmanacSpacing.sm),
        for (var i = 0; i < _starts.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AlmanacTimeField(
                  controller: _starts[i],
                  label: l10n.startTime,
                  onChanged: () => setState(() {}),
                ),
              ),
              const SizedBox(width: AlmanacSpacing.xs),
              Expanded(
                child: InputDecorator(
                  decoration: eventFormInputDecoration(
                    context,
                    labelText: l10n.endTime,
                  ),
                  child: Text(
                    _endLabel(i),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: context.almanacColors.muted,
                    ),
                  ),
                ),
              ),
              if (_starts.length > 1) ...[
                const SizedBox(width: AlmanacSpacing.xs),
                EventFormSideChip(
                  icon: Icons.close_rounded,
                  onTap: () => _removeStart(i),
                ),
              ],
            ],
          ),
          const SizedBox(height: AlmanacSpacing.xs),
        ],
        _AddRow(label: l10n.bookingAddFillWindow, onTap: _addStart),
      ],
    );
  }

  Widget _formTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.bookingFormFieldsTitle,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: context.almanacColors.muted),
        ),
        const SizedBox(height: AlmanacSpacing.sm),
        for (var i = 0; i < _fields.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: EventFormTextField(
                  controller: _fields[i].label,
                  labelText: _fields[i].isChecklist
                      ? l10n.bookingFormFieldLabel
                      : l10n.bookingAddFormFieldText,
                ),
              ),
              if (_fields.length > 1) ...[
                const SizedBox(width: AlmanacSpacing.xs),
                EventFormSideChip(
                  icon: Icons.close_rounded,
                  onTap: () => _removeField(i),
                ),
              ],
            ],
          ),
          if (_fields[i].isChecklist) ...[
            const SizedBox(height: AlmanacSpacing.xs),
            for (var o = 0; o < _fields[i].options.length; o++)
              Padding(
                padding: const EdgeInsets.only(
                  left: AlmanacSpacing.md,
                  bottom: AlmanacSpacing.xs,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: EventFormTextField(
                        controller: _fields[i].options[o],
                        labelText: l10n.bookingChecklistOptionLabel,
                      ),
                    ),
                    if (_fields[i].options.length > 1) ...[
                      const SizedBox(width: AlmanacSpacing.xs),
                      EventFormSideChip(
                        icon: Icons.close_rounded,
                        onTap: () {
                          setState(() {
                            _fields[i].options.removeAt(o).dispose();
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(
                left: AlmanacSpacing.md,
                bottom: AlmanacSpacing.sm,
              ),
              child: _AddRow(
                label: l10n.bookingAddChecklistOption,
                onTap: () {
                  setState(() {
                    _fields[i].options.add(TextEditingController());
                  });
                },
              ),
            ),
          ] else
            const SizedBox(height: AlmanacSpacing.sm),
        ],
        Row(
          children: [
            Expanded(
              child: _AddRow(
                label: l10n.bookingAddFormFieldText,
                onTap: _addTextField,
              ),
            ),
            const SizedBox(width: AlmanacSpacing.xs),
            Expanded(
              child: _AddRow(
                label: l10n.bookingAddFormFieldChecklist,
                onTap: _addChecklistField,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ServiceListCard extends StatelessWidget {
  const _ServiceListCard({
    required this.service,
    required this.l10n,
    required this.onEdit,
    required this.onDelete,
  });

  final SpaceService service;
  final AppLocalizations l10n;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final windows = [
      for (final start in service.slotStarts)
        EventTimeInterval(
          startTime: formatAlmanacTime(_timeOf(start)),
          endTime: formatAlmanacTime(_timeOf(start + service.durationMinutes)),
        ),
    ];
    return Material(
      key: SpaceBookingSetupSheet.serviceCardKey(service.id),
      color: scheme.surfaceContainerHigh,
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
                      service.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AlmanacSpacing.xs),
                    if (windows.isNotEmpty)
                      Wrap(
                        spacing: AlmanacSpacing.xs,
                        runSpacing: AlmanacSpacing.xxs,
                        children: [
                          for (final window in windows)
                            _ServiceTimeChip(label: formatTimeInterval(window)),
                        ],
                      )
                    else
                      Text(
                        l10n.durationMinutes(service.durationMinutes),
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: AlmanacSpacing.xs),
                    Text(
                      service.hasCycle
                          ? '${l10n.durationMinutes(service.durationMinutes)} · ${l10n.cycleSummary(service.workDays, service.restDays)}'
                          : l10n.durationMinutes(service.durationMinutes),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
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

  static TimeOfDay _timeOf(int minutes) {
    final clamped = minutes.clamp(0, 24 * 60 - 1);
    return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
  }
}

class _ServiceTimeChip extends StatelessWidget {
  const _ServiceTimeChip({required this.label});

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

class _AddRow extends StatelessWidget {
  const _AddRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
      borderRadius: AlmanacRadius.control,
      child: InkWell(
        onTap: onTap,
        borderRadius: AlmanacRadius.control,
        child: SizedBox(
          height: AlmanacFieldLayout.height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AlmanacSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, color: scheme.onSurface),
                const SizedBox(width: AlmanacSpacing.xs),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
