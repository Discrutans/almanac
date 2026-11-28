import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/calendar_types.dart';
import '../calendar/widgets/forms/reminder_offset_block.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_card.dart';
import '../core/ui/almanac_scroll.dart';
import '../state/app_providers.dart';
import '../state/calendar_filter_providers.dart';
import '../state/inbox_attention_providers.dart';

class InboxIncomingPanel extends ConsumerWidget {
  const InboxIncomingPanel({super.key, this.onOpenEvent});

  final ValueChanged<AppEvent>? onOpenEvent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final raw = ref.watch(inboxIncomingEventsProvider);
    final filter = ref.watch(inboxColorFilterProvider);
    final events = filterEventsByColor(raw, filter);
    final bells = ref.watch(localDataStoreProvider).inboxLocalBellMinutes;
    final scheme = Theme.of(context).colorScheme;
    final dates = MaterialLocalizations.of(context);

    if (events.isEmpty) {
      return ListView(
        physics: AlmanacScroll.sheetPhysics(context),
        padding: EdgeInsets.zero,
        children: [
          Text(
            l10n.inboxIncomingEmpty,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: context.almanacColors.muted),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: AlmanacScroll.sheetPhysics(context),
      cacheExtent: AlmanacScroll.listCacheExtent,
      padding: EdgeInsets.zero,
      itemCount: events.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AlmanacSpacing.xs),
      itemBuilder: (context, index) {
        final event = events[index];
        final author =
            (event.authorDisplayName?.trim().isNotEmpty ?? false)
            ? event.authorDisplayName!.trim()
            : l10n.inboxUnknownAuthor;
        final localBell = bells[event.id];
        final hasBell = event.reminderMinutesBefore != null || localBell != null;
        return AlmanacCard(
          onTap: onOpenEvent == null ? null : () => onOpenEvent!(event),
          padding: const EdgeInsets.symmetric(
            horizontal: AlmanacSpacing.sm,
            vertical: AlmanacSpacing.xs,
          ),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: event.color,
                  borderRadius: AlmanacRadius.chip,
                ),
                child: const SizedBox(width: 8, height: 32),
              ),
              const SizedBox(width: AlmanacSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      '$author · ${dates.formatMediumDate(event.start.toLocal())}'
                      '${event.startTime.isEmpty ? '' : ' ${event.startTime}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (event.isTimed)
                IconButton(
                  tooltip: localBell != null
                      ? l10n.inboxLocalBellClearTooltip
                      : l10n.inboxLocalBellTooltip,
                  onPressed: () => _toggleBell(context, ref, event, localBell),
                  icon: Icon(
                    hasBell
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_none_outlined,
                    color: localBell != null
                        ? context.profileHighlight.accentEnd
                        : scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _toggleBell(
    BuildContext context,
    WidgetRef ref,
    AppEvent event,
    int? currentMinutes,
  ) async {
    final store = ref.read(localDataStoreProvider);
    if (currentMinutes != null) {
      store.setInboxLocalBellMinutes(eventId: event.id, minutes: null);
      bumpInboxAttention(ref);
      return;
    }
    final picked = await showAlmanacReminderOffsetPicker(
      context: context,
      initialMinutes: store.defaultReminderMinutes ?? 15,
    );
    if (picked == null) return;
    store.setInboxLocalBellMinutes(eventId: event.id, minutes: picked);
    bumpInboxAttention(ref);
  }
}
