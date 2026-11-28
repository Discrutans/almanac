import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/space_types.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_card.dart';
import '../core/ui/almanac_scroll.dart';
import '../inbox/inbox_attention.dart';
import '../state/app_providers.dart';
import '../state/space_providers.dart';

class InboxBookingPanel extends ConsumerWidget {
  const InboxBookingPanel({
    super.key,
    this.onOpenRequest,
    this.onCancelRequest,
  });

  final ValueChanged<SpaceBookingRequest>? onOpenRequest;
  final ValueChanged<SpaceBookingRequest>? onCancelRequest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spaceId = ref.watch(activeProfileIdProvider);
    final async = ref.watch(spaceRequestsProvider(spaceId));
    final scheme = Theme.of(context).colorScheme;
    final dates = MaterialLocalizations.of(context);

    return async.when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ListView(
        physics: AlmanacScroll.sheetPhysics(context),
        children: [
          Text(
            l10n.inboxLoadFailed('$error'),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.error),
          ),
        ],
      ),
      data: (requests) {
        final upcoming = upcomingConfirmedBookings(
          requests,
          now: DateTime.now(),
        );
        if (upcoming.isEmpty) {
          return ListView(
            physics: AlmanacScroll.sheetPhysics(context),
            children: [
              Text(
                l10n.inboxBookingEmpty,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.almanacColors.muted,
                ),
              ),
            ],
          );
        }
        return ListView.separated(
          physics: AlmanacScroll.sheetPhysics(context),
          cacheExtent: AlmanacScroll.listCacheExtent,
          itemCount: upcoming.length,
          separatorBuilder: (context, index) =>
              const SizedBox(height: AlmanacSpacing.xs),
          itemBuilder: (context, index) {
            final request = upcoming[index];
            final title = memberDisplayName(
              request.fields,
              fallback: l10n.inboxUnknownAuthor,
            );
            final start = request.start.toLocal();
            return AlmanacCard(
              onTap: onOpenRequest == null
                  ? null
                  : () => onOpenRequest!(request),
              padding: const EdgeInsets.symmetric(
                horizontal: AlmanacSpacing.sm,
                vertical: AlmanacSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          '${dates.formatMediumDate(start)} '
                          '${start.hour.toString().padLeft(2, '0')}:'
                          '${start.minute.toString().padLeft(2, '0')}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (onCancelRequest != null)
                    IconButton(
                      tooltip: l10n.cancelBooking,
                      onPressed: () => onCancelRequest!(request),
                      icon: const Icon(Icons.event_busy_outlined),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
