import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../onboarding/onboarding_keys.dart';
import '../../../profiles/profile_switcher.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/almanac_motion.dart';
import '../../../core/theme/almanac_tokens.dart';
import '../../../core/ui/almanac_buttons.dart';
import '../../../core/ui/almanac_card.dart';
import '../../../state/app_providers.dart';
import '../../../state/calendar_events_notifier.dart';
import '../../../state/inbox_attention_providers.dart';
import 'calendar_period_swipe.dart';

/// Верхняя навигация календаря: стрелки, дата, настройки, лоток, профиль.
class CalendarTopNavBar extends ConsumerWidget {
  const CalendarTopNavBar({
    super.key,
    required this.title,
    required this.navDirection,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenSettings,
    this.onManageProfiles,
    this.settingsOpen = false,
    this.previousTooltip,
    this.nextTooltip,
    this.onOpenInbox,
    this.inboxOpen = false,
    this.enableTitleSwipe = false,
  });

  final String title;
  final int navDirection;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onOpenSettings;
  final VoidCallback? onManageProfiles;
  final bool settingsOpen;
  final String? previousTooltip;
  final String? nextTooltip;
  final VoidCallback? onOpenInbox;
  final bool inboxOpen;
  final bool enableTitleSwipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final access = ref.watch(activeProfileAccessProvider);
    final showInbox = onOpenInbox != null && !access.canBookOnly;
    final inboxCount = showInbox
        ? ref.watch(undatedInboxEventsProvider).length +
              ref.watch(inboxIncomingEventsProvider).length
        : 0;
    return AlmanacCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AlmanacSpacing.xs,
        vertical: AlmanacSpacing.xxs + 2,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final trailingMax =
              (constraints.maxWidth -
                      AlmanacSizes.navButtonSize * 2 -
                      AlmanacSpacing.xxs * 3)
                  .clamp(0.0, 220.0);
          return Row(
            children: [
              AlmanacNavButton(
                icon: Icons.chevron_left_rounded,
                tooltip: previousTooltip ?? l10n.previousPeriod,
                onPressed: onPrevious,
              ),
              const SizedBox(width: AlmanacSpacing.xxs),
              Expanded(
                child: CalendarPeriodSwipeDetector(
                  enabled:
                      enableTitleSwipe &&
                      onPrevious != null &&
                      onNext != null,
                  onPrevious: onPrevious ?? () {},
                  onNext: onNext ?? () {},
                  child: SizedBox(
                    height: AlmanacSizes.navButtonSize,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _AnimatedNavTitle(
                        title: title,
                        direction: navDirection,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AlmanacSpacing.xxs),
              AlmanacNavButton(
                icon: Icons.chevron_right_rounded,
                tooltip: nextTooltip ?? l10n.nextPeriod,
                onPressed: onNext,
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: 0,
                  maxWidth: trailingMax,
                  maxHeight: AlmanacSizes.iconButton,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: AlmanacSpacing.xxs),
                      AlmanacIconButton(
                        key: OnboardingKeys.settings,
                        icon: settingsOpen
                            ? Icons.settings_rounded
                            : Icons.settings_outlined,
                        tooltip: l10n.openSettingsTooltip,
                        variant: AlmanacIconButtonVariant.surface,
                        selected: settingsOpen,
                        onPressed: onOpenSettings,
                      ),
                      if (showInbox) ...[
                        const SizedBox(width: AlmanacSpacing.xxs),
                        AlmanacIconButton(
                          key: OnboardingKeys.inbox,
                          icon: inboxOpen ? Icons.inbox : Icons.inbox_outlined,
                          tooltip: l10n.inboxTooltip,
                          variant: AlmanacIconButtonVariant.surface,
                          selected: inboxOpen,
                          badgeCount: inboxCount,
                          onPressed: onOpenInbox,
                        ),
                      ],
                      const SizedBox(width: AlmanacSpacing.xxs),
                      ProfileSwitcher(
                        compact: true,
                        onManageProfiles: onManageProfiles,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AnimatedNavTitle extends StatefulWidget {
  const _AnimatedNavTitle({required this.title, required this.direction});

  final String title;
  final int direction;

  @override
  State<_AnimatedNavTitle> createState() => _AnimatedNavTitleState();
}

class _AnimatedNavTitleState extends State<_AnimatedNavTitle> {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedSwitcher(
      duration: AlmanacDurations.smooth,
      switchInCurve: AlmanacCurves.enter,
      switchOutCurve: AlmanacCurves.exit,
      transitionBuilder: (child, animation) {
        if (widget.direction == 0) {
          return almanacSlideFadeTransition(
            child,
            animation,
            begin: const Offset(0, 0.04),
          );
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: AlmanacCurves.enter,
          reverseCurve: AlmanacCurves.exit,
        );
        final isIncoming = animation is! ReverseAnimation;
        final tween = isIncoming
            ? Tween<Offset>(
                begin: Offset(widget.direction * 0.12, 0),
                end: Offset.zero,
              )
            : Tween<Offset>(
                begin: Offset.zero,
                end: Offset(-widget.direction * 0.12, 0),
              );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: tween.animate(curved), child: child),
        );
      },
      layoutBuilder: (currentChild, previousChildren) {
        return currentChild ?? const SizedBox.shrink();
      },
      child: Text(
        widget.title,
        key: ValueKey(widget.title),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          height: 1.05,
          letterSpacing: -0.3,
          color: scheme.onSurface,
        ),
      ),
    );
  }
}
