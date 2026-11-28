import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../calendar/calendar_types.dart';
import '../cloud/space_types.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_segmented_bar.dart';
import '../state/app_providers.dart';
import 'inbox_attention.dart';
import 'inbox_booking_panel.dart';
import 'inbox_incoming_panel.dart';
import 'inbox_undated_panel.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
class InboxSheetBody extends ConsumerStatefulWidget {
  const InboxSheetBody({
    super.key,
    this.onCreateUndated,
    this.onOpenEvent,
    this.onOpenIncoming,
    this.onOpenBookingRequest,
    this.onCancelBookingRequest,
  });

  final VoidCallback? onCreateUndated;
  final ValueChanged<AppEvent>? onOpenEvent;
  final ValueChanged<AppEvent>? onOpenIncoming;
  final ValueChanged<SpaceBookingRequest>? onOpenBookingRequest;
  final ValueChanged<SpaceBookingRequest>? onCancelBookingRequest;

  @override
  ConsumerState<InboxSheetBody> createState() => _InboxSheetBodyState();
}

class _InboxSheetBodyState extends ConsumerState<InboxSheetBody> {
  late final PageController _pages;
  var _index = 0;

  @override
  void initState() {
    super.initState();
    _pages = PageController();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  String _label(AppLocalizations l10n, InboxSheetTab tab) {
    return switch (tab) {
      InboxSheetTab.incoming => l10n.inboxIncomingTab,
      InboxSheetTab.undated => l10n.undatedInboxSectionTitle,
      InboxSheetTab.booking => l10n.inboxBookingTab,
    };
  }

  Widget _panel(InboxSheetTab tab, {required int tabCount}) {
    return switch (tab) {
      InboxSheetTab.incoming => InboxIncomingPanel(
        onOpenEvent: widget.onOpenIncoming ?? widget.onOpenEvent,
      ),
      InboxSheetTab.undated => InboxUndatedPanel(
        showSectionTitle: tabCount == 1,
        onCreateUndated: widget.onCreateUndated,
        onOpenEvent: widget.onOpenEvent,
      ),
      InboxSheetTab.booking => InboxBookingPanel(
        onOpenRequest: widget.onOpenBookingRequest,
        onCancelRequest: widget.onCancelBookingRequest,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final access = ref.watch(activeProfileAccessProvider);
    final tabs = inboxTabsFor(access);
    if (tabs.isEmpty) return const SizedBox.shrink();

    final index = _index.clamp(0, tabs.length - 1);
    if (tabs.length == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _panel(tabs.first, tabCount: tabs.length)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AlmanacSegmentedBar<InboxSheetTab>(
          values: tabs,
          selected: tabs[index],
          onChanged: (tab) {
            final next = tabs.indexOf(tab);
            if (next < 0 || next == index) return;
            setState(() => _index = next);
            _pages.animateToPage(
              next,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
            );
          },
          labelOf: (tab) => _label(l10n, tab),
        ),
        const SizedBox(height: AlmanacSpacing.sm),
        Expanded(
          child: PageView(
            controller: _pages,
            onPageChanged: (value) => setState(() => _index = value),
            children: [
              for (final tab in tabs) _panel(tab, tabCount: tabs.length),
            ],
          ),
        ),
      ],
    );
  }
}
