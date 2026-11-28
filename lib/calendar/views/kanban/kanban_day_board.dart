import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_motion.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_card.dart';
import '../../../core/ui/almanac_scroll.dart';
import '../../calendar_types.dart';
import '../../event_display_info.dart';
import '../../event_profile_visual.dart';
import '../../widgets/forms/checklist_tree.dart';
import 'kanban_board_logic.dart';

/// Проверено 2026-11-03: не менять без явного запроса.
/// Канбан одного дня: To do / Doing / Done. Свайп дня в режиме доски.
class KanbanDayBoard extends StatelessWidget {
  const KanbanDayBoard({
    super.key,
    required this.date,
    required this.events,
    required this.activeProfileId,
    required this.onEditEvent,
    this.onViewEvent,
    this.onEventUpdated,
    this.onEventsUpdated,
    this.profileNamesById = const {},
    this.lockedByOtherEventIds = const {},
    this.navDirection = 0,
  });

  static const todoColumnKey = ValueKey('kanban-column-todo');
  static const doingColumnKey = ValueKey('kanban-column-doing');
  static const doneColumnKey = ValueKey('kanban-column-done');

  static ValueKey<String> cardKey(String eventId) =>
      ValueKey('kanban-card-$eventId');

  final DateTime date;
  final List<AppEvent> events;
  final String activeProfileId;
  final ValueChanged<AppEvent> onEditEvent;
  final ValueChanged<AppEvent>? onViewEvent;
  final ValueChanged<AppEvent>? onEventUpdated;
  final ValueChanged<List<AppEvent>>? onEventsUpdated;
  final Map<String, String> profileNamesById;
  final Set<String> lockedByOtherEventIds;
  final int navDirection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dayEvents = kanbanEventsOnDate(events, date);
    return AnimatedSwitcher(
      duration: AlmanacDurations.smooth,
      switchInCurve: AlmanacCurves.enter,
      switchOutCurve: AlmanacCurves.exit,
      layoutBuilder: (currentChild, _) =>
          currentChild ?? const SizedBox.shrink(),
      transitionBuilder: (child, animation) {
        return almanacCalendarViewTransition(
          child,
          animation,
          direction: navDirection,
        );
      },
      child: Padding(
        key: ValueKey('kanban-day-${date.year}-${date.month}-${date.day}'),
        padding: const EdgeInsets.symmetric(horizontal: AlmanacSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final column in [
              (
                status: EventBoardStatus.todo,
                key: todoColumnKey,
                title: l10n.kanbanTodo,
              ),
              (
                status: EventBoardStatus.doing,
                key: doingColumnKey,
                title: l10n.kanbanDoing,
              ),
              (
                status: EventBoardStatus.done,
                key: doneColumnKey,
                title: l10n.kanbanDone,
              ),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlmanacSpacing.xxs,
                  ),
                  child: _KanbanColumn(
                    key: column.key,
                    title: column.title,
                    events: kanbanColumnEvents(dayEvents, column.status),
                    emptyLabel: l10n.kanbanEmptyColumn,
                    activeProfileId: activeProfileId,
                    profileNamesById: profileNamesById,
                    lockedByOtherEventIds: lockedByOtherEventIds,
                    onEditEvent: onEditEvent,
                    onViewEvent: onViewEvent,
                    onDrop: (event, index) {
                      final changed = kanbanMovedEvents(
                        dayEvents: dayEvents,
                        eventId: event.id,
                        toStatus: column.status,
                        toIndex: index,
                        lockedByOtherEventIds: lockedByOtherEventIds,
                      );
                      if (changed.isEmpty) return;
                      final batch = onEventsUpdated;
                      if (batch != null) {
                        batch(changed);
                        return;
                      }
                      for (final next in changed) {
                        onEventUpdated?.call(next);
                      }
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _KanbanColumn extends StatelessWidget {
  const _KanbanColumn({
    super.key,
    required this.title,
    required this.events,
    required this.emptyLabel,
    required this.activeProfileId,
    required this.profileNamesById,
    required this.lockedByOtherEventIds,
    required this.onEditEvent,
    required this.onViewEvent,
    required this.onDrop,
  });

  final String title;
  final List<AppEvent> events;
  final String emptyLabel;
  final String activeProfileId;
  final Map<String, String> profileNamesById;
  final Set<String> lockedByOtherEventIds;
  final ValueChanged<AppEvent> onEditEvent;
  final ValueChanged<AppEvent>? onViewEvent;
  final void Function(AppEvent event, int index) onDrop;

  bool _canDrag(AppEvent event) =>
      kanbanEventCanDrag(event, lockedByOtherEventIds: lockedByOtherEventIds);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlmanacCard(
      elevated: false,
      padding: const EdgeInsets.fromLTRB(
        AlmanacSpacing.xs,
        AlmanacSpacing.sm,
        AlmanacSpacing.xs,
        AlmanacSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
          Expanded(
            child: DragTarget<AppEvent>(
              onWillAcceptWithDetails: (details) => _canDrag(details.data),
              onAcceptWithDetails: (details) =>
                  onDrop(details.data, events.length),
              builder: (context, candidate, rejected) {
                final highlight = candidate.isNotEmpty;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: highlight
                        ? scheme.primary.withValues(alpha: 0.08)
                        : null,
                    borderRadius: AlmanacRadius.control,
                  ),
                  child: events.isEmpty
                      ? Center(
                          child: Text(
                            emptyLabel,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        )
                      : ListView.separated(
                          padding: EdgeInsets.zero,
                          cacheExtent: AlmanacScroll.listCacheExtent,
                          itemCount: events.length + 1,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: AlmanacSpacing.xs),
                          itemBuilder: (context, index) {
                            if (index == events.length) {
                              return const SizedBox(height: 48);
                            }
                            final event = events[index];
                            return _KanbanCard(
                              event: event,
                              canDrag: _canDrag(event),
                              activeProfileId: activeProfileId,
                              profileLabel: _profileLabel(context, event),
                              onOpen: () => (onViewEvent ?? onEditEvent)(event),
                              onInsert: (incoming) => onDrop(incoming, index),
                            );
                          },
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String? _profileLabel(BuildContext context, AppEvent event) {
    if (profileNamesById.isEmpty) return null;
    final profileId = event.contextProfileId;
    if (profileId == null || profileId == activeProfileId) return null;
    final name = profileNamesById[profileId];
    if (name == null) return null;
    return AppLocalizations.of(context).eventProfileLabel(name);
  }
}

class _KanbanCard extends StatelessWidget {
  const _KanbanCard({
    required this.event,
    required this.canDrag,
    required this.activeProfileId,
    required this.profileLabel,
    required this.onOpen,
    required this.onInsert,
  });

  final AppEvent event;
  final bool canDrag;
  final String activeProfileId;
  final String? profileLabel;
  final VoidCallback onOpen;
  final ValueChanged<AppEvent> onInsert;

  Widget _body({bool forFeedback = false}) {
    return _KanbanCardBody(
      key: forFeedback
          ? ValueKey('kanban-card-feedback-${event.id}')
          : KanbanDayBoard.cardKey(event.id),
      event: event,
      activeProfileId: activeProfileId,
      profileLabel: profileLabel,
      onOpen: onOpen,
    );
  }

  @override
  Widget build(BuildContext context) {
    final target = DragTarget<AppEvent>(
      onWillAcceptWithDetails: (details) =>
          kanbanEventCanDrag(details.data) && details.data.id != event.id,
      onAcceptWithDetails: (details) => onInsert(details.data),
      builder: (context, candidate, rejected) {
        return DecoratedBox(
          decoration: BoxDecoration(
            border: candidate.isNotEmpty
                ? Border(
                    top: BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                      width: 2,
                    ),
                  )
                : null,
          ),
          child: _body(),
        );
      },
    );

    if (!canDrag) return target;
    final immediateDrag = switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => false,
      _ => true,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final feedbackWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 96.0;
        final feedback = SizedBox(
          width: feedbackWidth,
          child: Material(
            elevation: 6,
            color: Colors.transparent,
            borderRadius: AlmanacRadius.control,
            clipBehavior: Clip.antiAlias,
            child: Opacity(opacity: 0.92, child: _body(forFeedback: true)),
          ),
        );
        final childWhenDragging = Opacity(opacity: 0.35, child: target);
        if (immediateDrag) {
          return Draggable<AppEvent>(
            data: event,
            feedback: feedback,
            childWhenDragging: childWhenDragging,
            maxSimultaneousDrags: 1,
            child: target,
          );
        }
        return LongPressDraggable<AppEvent>(
          data: event,
          feedback: feedback,
          childWhenDragging: childWhenDragging,
          child: target,
        );
      },
    );
  }
}

class _KanbanCardBody extends StatelessWidget {
  const _KanbanCardBody({
    super.key,
    required this.event,
    required this.activeProfileId,
    required this.profileLabel,
    required this.onOpen,
  });

  final AppEvent event;
  final String activeProfileId;
  final String? profileLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => _buildCard(context);

  Widget _buildCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final marker = eventMarkerColor(event, activeProfileId);
    final fill = Color.alphaBlend(
      eventSurfaceTint(event, activeProfileId, alpha: 0.52),
      scheme.surface,
    );
    final display = EventDisplayInfo.from(
      event,
      l10n,
      profileLabel: profileLabel,
      omitEventTime: true,
      omitChecklistProgress: true,
      compactMetaLabels: true,
    );
    final kindLabel = display.isScheduleEvent
        ? l10n.entryKindWorkSchedule
        : l10n.viewEntryTitleForKind(event.kind);
    final checklistTotal = event.kind == CalendarEntryKind.checklist
        ? event.checklistTotalCount
        : 0;
    final details = display.detailLines.take(2).toList();
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: fill,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: AlmanacRadius.control,
        side: BorderSide(color: marker.withValues(alpha: 0.7), width: 1),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AlmanacSpacing.xs,
            AlmanacSpacing.xs,
            AlmanacSpacing.xs,
            AlmanacSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(display.listIcon, size: 14, color: marker),
                  const SizedBox(width: AlmanacSpacing.xxs),
                  Expanded(
                    child: Text(
                      kindLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AlmanacSpacing.xxs),
              Text(
                display.title,
                maxLines: 4,
                softWrap: true,
                overflow: TextOverflow.visible,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              if (display.timeRange != null &&
                  display.timeRange!.isNotEmpty) ...[
                const SizedBox(height: AlmanacSpacing.xxs),
                Text(
                  display.timeRange!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              for (final line in details) ...[
                const SizedBox(height: AlmanacSpacing.xxs),
                Text(
                  line,
                  maxLines: 2,
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.25,
                  ),
                ),
              ],
              if (profileLabel != null) ...[
                const SizedBox(height: AlmanacSpacing.xxs),
                Text(
                  profileLabel!,
                  maxLines: 2,
                  softWrap: true,
                  overflow: TextOverflow.visible,
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (checklistTotal > 0) ...[
                const SizedBox(height: AlmanacSpacing.xs),
                CompactChecklistProgress(
                  completed: event.checklistCompletedCount,
                  total: checklistTotal,
                  color: marker,
                  label: l10n.checklistsCountShort(
                    event.checklistCompletedCount,
                    checklistTotal,
                  ),
                ),
              ],
              if (display.metaChips.isNotEmpty) ...[
                const SizedBox(height: AlmanacSpacing.xxs),
                Wrap(
                  spacing: AlmanacSpacing.xs,
                  runSpacing: AlmanacSpacing.xxs,
                  children: [
                    for (final chip in display.metaChips.take(4))
                      Icon(chip.icon, size: 14, color: scheme.onSurfaceVariant),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
