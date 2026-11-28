import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/ui/almanac_buttons.dart';
import '../../../state/agenda_collapse_notifier.dart';
import '../../../state/calendar_filter_providers.dart';
import '../../../state/calendar_navigation_notifier.dart';
import '../../../state/calendar_toolbar_providers.dart';
import '../../calendar_today_visibility.dart';
import '../../../state/app_providers.dart';
import '../../../state/calendar_events_notifier.dart';
import '../../../state/inbox_attention_providers.dart';
import '../../../core/theme/almanac_motion.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../onboarding/onboarding_keys.dart';
import '../../calendar_types.dart';
import 'calendar_mode_switcher.dart';
import 'event_color_filter_bar.dart';

/// Панель под шапкой: режим календаря, сегодня и фильтр по цвету.
/// Проверено 2026-11-03: не менять без явного запроса.
class CalendarToolbar extends ConsumerStatefulWidget {
  const CalendarToolbar({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.events,
    this.agendaBoard = false,
    this.switcher,
    this.hideCalendarActions = false,
    this.allowModeReselect = false,
    this.inboxOpen = false,
  });

  final CalendarMode mode;
  final ValueChanged<CalendarMode> onModeChanged;
  final List<AppEvent> events;
  final bool agendaBoard;
  final Widget? switcher;
  final bool hideCalendarActions;
  final bool allowModeReselect;
  final bool inboxOpen;

  @override
  ConsumerState<CalendarToolbar> createState() => _CalendarToolbarState();
}

class _CalendarToolbarState extends ConsumerState<CalendarToolbar> {
  final _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  var _filterOpen = false;

  @override
  void didUpdateWidget(covariant CalendarToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.inboxOpen != oldWidget.inboxOpen ||
        (widget.hideCalendarActions && !widget.inboxOpen)) {
      _removeOverlay();
    }
  }

  List<AppEvent> _filterSourceEvents() {
    if (widget.inboxOpen) {
      return [
        ...ref.read(undatedInboxEventsProvider),
        ...ref.read(inboxIncomingEventsProvider),
      ];
    }
    return widget.events;
  }

  StateProvider<Set<int>> _filterProvider() {
    return widget.inboxOpen
        ? inboxColorFilterProvider
        : eventColorFilterProvider;
  }

  @override
  void dispose() {
    _removeOverlay(markDirty: false);
    super.dispose();
  }

  void _removeOverlay({bool markDirty = true}) {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (_filterOpen && markDirty && mounted) {
      setState(() => _filterOpen = false);
    } else {
      _filterOpen = false;
    }
  }

  void _toggleFilterOverlay() {
    if (_filterOpen) {
      _removeOverlay();
      return;
    }

    final colors = collectEventColorValues(_filterSourceEvents());
    if (colors.length <= 1) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _filterOpen) return;
      _showOverlay();
    });
  }

  void _showOverlay() {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) {
        final scheme = Theme.of(overlayContext).colorScheme;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removeOverlay,
                child: const SizedBox.expand(),
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.bottomRight,
              followerAnchor: Alignment.topRight,
              offset: const Offset(0, 4),
              child: Material(
                elevation: AlmanacElevation.raised,
                shadowColor: scheme.shadow.withValues(alpha: 0.22),
                borderRadius: AlmanacRadius.card,
                clipBehavior: Clip.antiAlias,
                color: scheme.surfaceContainerHigh,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: EventColorFilterPopup(
                    events: _filterSourceEvents(),
                    filterProvider: _filterProvider(),
                    onClose: _removeOverlay,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_overlayEntry!);
    setState(() => _filterOpen = true);
  }

  void _onModeChanged(CalendarMode mode) {
    if (mode == CalendarMode.agenda && widget.mode == CalendarMode.agenda) {
      final store = ref.read(localDataStoreProvider);
      store.setAgendaBoard(!widget.agendaBoard);
      ref.read(weekGridPrefsRevisionProvider.notifier).state++;
      return;
    }
    widget.onModeChanged(mode);
  }

  bool _showTodayButton(
    CalendarNavigationState nav,
    CalendarToolbarViewState? viewState,
  ) {
    return shouldShowCalendarTodayButton(
      mode: widget.mode,
      nav: nav,
      today: DateTime.now(),
      viewState: viewState,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final nav = ref.watch(calendarNavigationProvider);
    final navNotifier = ref.read(calendarNavigationProvider.notifier);
    final viewState = ref.watch(calendarToolbarViewStateProvider);
    final undated = ref.watch(undatedInboxEventsProvider);
    final incoming = ref.watch(inboxIncomingEventsProvider);
    final colorFilter = ref.watch(_filterProvider());
    final colors = collectEventColorValues(
      widget.inboxOpen ? [...undated, ...incoming] : widget.events,
    );
    final canFilter = colors.length > 1;
    final showInboxFilter = !widget.hideCalendarActions || widget.inboxOpen;
    final filterActive = _filterOpen || colorFilter.isNotEmpty;
    final showToday = _showTodayButton(nav, viewState);
    final agendaMonthKeyValue = agendaMonthKey(nav.focusedMonth);
    final agendaDaysWithEvents = widget.mode == CalendarMode.agenda
        ? agendaDaysWithEventsForMonth(widget.events, nav.focusedMonth)
        : const <DateTime>[];
    final showAgendaCollapse =
        widget.mode == CalendarMode.agenda &&
        !widget.agendaBoard &&
        agendaDaysWithEvents.isNotEmpty;
    ref.watch(
      agendaCollapseProvider.select(
        (state) => state.collapsedByMonth[agendaMonthKeyValue],
      ),
    );
    final allAgendaExpanded = showAgendaCollapse
        ? ref
              .read(agendaCollapseProvider.notifier)
              .areAllExpanded(agendaMonthKeyValue, agendaDaysWithEvents)
        : true;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child:
              widget.switcher ??
              KeyedSubtree(
                key: OnboardingKeys.modes,
                child: CalendarModeSwitcher(
                  mode: widget.mode,
                  agendaBoard: widget.agendaBoard,
                  onModeChanged: _onModeChanged,
                  allowReselect:
                      widget.allowModeReselect ||
                      widget.mode == CalendarMode.agenda,
                ),
              ),
        ),
        if (!widget.agendaBoard)
          AlmanacAnimatedToolbarSlot(
            visible: showAgendaCollapse && !widget.hideCalendarActions,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AlmanacGap.xxs,
                AlmanacIconButton(
                  key: OnboardingKeys.collapse,
                  icon: allAgendaExpanded
                      ? Icons.unfold_less_rounded
                      : Icons.unfold_more_rounded,
                  tooltip: allAgendaExpanded
                      ? l10n.agendaCollapseAll
                      : l10n.agendaExpandAll,
                  variant: AlmanacIconButtonVariant.surface,
                  onPressed: () {
                    ref
                        .read(agendaCollapseProvider.notifier)
                        .toggleCollapseAll(
                          agendaMonthKeyValue,
                          agendaDaysWithEvents,
                        );
                  },
                ),
              ],
            ),
          ),
        AlmanacAnimatedToolbarSlot(
          visible: showToday && !widget.hideCalendarActions,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AlmanacGap.xxs,
              AlmanacIconButton(
                key: OnboardingKeys.today,
                icon: Icons.today_rounded,
                tooltip: l10n.jumpToTodayChip,
                variant: AlmanacIconButtonVariant.surface,
                onPressed: navNotifier.goToToday,
              ),
            ],
          ),
        ),
        AlmanacAnimatedToolbarSlot(
          visible: canFilter && showInboxFilter,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AlmanacGap.xxs,
              CompositedTransformTarget(
                link: _layerLink,
                child: AlmanacIconButton(
                  key: OnboardingKeys.filter,
                  icon: filterActive
                      ? Icons.filter_alt
                      : Icons.filter_alt_outlined,
                  tooltip: colorFilter.isEmpty
                      ? l10n.colorFilterTooltip
                      : l10n.colorFilterActiveLabel(colorFilter.length),
                  variant: AlmanacIconButtonVariant.surface,
                  selected: filterActive,
                  badgeCount: colorFilter.length,
                  onPressed: _toggleFilterOverlay,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
