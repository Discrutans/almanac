import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../inbox/inbox_attention.dart';
import '../calendar/calendar_types.dart';
import 'app_providers.dart';
import 'calendar_events_notifier.dart';
import 'inbox_attention_revision.dart';
import 'space_providers.dart';

export 'inbox_attention_revision.dart';

/// Чужие датированные события, ещё не просмотренные.
final inboxIncomingEventsProvider = Provider<List<AppEvent>>((ref) {
  ref.watch(calendarEventsProvider);
  ref.watch(inboxAttentionRevisionProvider);
  final currentUserId = ref.watch(spaceCloudProvider).currentUserId;
  final seen = ref.watch(localDataStoreProvider).inboxSeenEventIds;
  final profileIds = ref.watch(visibleProfileIdsProvider);
  final repo = ref.watch(eventRepositoryProvider);
  final merged = <AppEvent>[];
  for (final profileId in profileIds) {
    merged.addAll(
      repo
          .getMasterEvents(profileId: profileId)
          .map((event) => event.copyWith(contextProfileId: profileId)),
    );
  }
  return inboxIncomingEvents(
    events: merged,
    currentUserId: currentUserId,
    seenIds: seen,
  );
});
