import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../calendar/widgets/chrome/almanac_mini_color_picker.dart';
import '../data/profiles/context_profile.dart';
import '../core/localization/app_localizations.dart';
import '../calendar/calendar_export_actions.dart';
import '../calendar/guest_calendar_actions.dart';
import '../calendar/test_calendar_fill.dart';
import '../calendar/widgets/test_calendar_fill_catalog_list.dart';
import '../state/calendar_events_notifier.dart';
import '../state/calendar_navigation_notifier.dart';
import '../cloud/firebase_bootstrap.dart';
import '../state/app_providers.dart';
import '../state/space_providers.dart';
import '../core/ui/almanac_sheets.dart';
import '../core/theme/almanac_theme.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_buttons.dart';
import '../core/ui/almanac_card.dart';
import '../core/ui/almanac_feedback.dart';
import '../core/ui/almanac_scroll.dart';
import '../core/ui/almanac_segmented_bar.dart';
import '../core/ui/almanac_switch_tile.dart';
import '../core/network/almanac_open_url.dart';
import '../calendar/widgets/week/week_hour_axis.dart';
import 'profile_manager_sheet.dart';
import 'settings_typography.dart';
import '../notifications/event_reminder_service.dart';
import '../calendar/widgets/forms/reminder_offset_block.dart';
import '../calendar/event_domain_state.dart';
import '../core/ui/almanac_duration_picker.dart';

part 'settings_actions.dart';
part 'settings_editor.dart';
part 'settings_sections.dart';
part 'guest_calendar_settings_section.dart';

/// 2026-11-24: Профиль / Календарь / Время / Данные.
/// 2026-11-19: вкладка Сервер убрана — пространства живут в Профиль.
enum SettingsSegment { profile, calendar, time, data }

/// Вкладки настроек в том же сегментном баре, что и режимы календаря.
class SettingsSegmentBar extends StatelessWidget {
  const SettingsSegmentBar({
    super.key,
    required this.values,
    required this.selected,
    required this.onChanged,
  });

  final List<SettingsSegment> values;
  final SettingsSegment selected;
  final ValueChanged<SettingsSegment> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlmanacSegmentedBar<SettingsSegment>(
      values: values,
      selected: selected,
      onChanged: onChanged,
      labelOf: (value) => switch (value) {
        SettingsSegment.profile => l10n.settingsGroupProfile,
        SettingsSegment.calendar => l10n.settingsGroupCalendar,
        SettingsSegment.time => l10n.settingsGroupTime,
        SettingsSegment.data => l10n.settingsGroupData,
      },
    );
  }
}

/// 2026-11-24: Профиль / Календарь / Время / Данные — явным запросом.
/// Настройки приложения: тема, язык, уведомления, Pomodoro и данные.
class SettingsSheet extends ConsumerStatefulWidget {
  const SettingsSheet({
    super.key,
    this.draftAccent,
    this.embedded = false,
    this.segment,
    this.onSegmentChanged,
    this.onOpenHintsTour,
  });

  final ValueNotifier<Color?>? draftAccent;
  final bool embedded;
  final SettingsSegment? segment;
  final ValueChanged<SettingsSegment>? onSegmentChanged;
  final VoidCallback? onOpenHintsTour;

  static List<SettingsSegment> segmentsFor() {
    return const [
      SettingsSegment.profile,
      SettingsSegment.calendar,
      SettingsSegment.time,
      SettingsSegment.data,
    ];
  }

  static Future<void> show(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draftAccent = ValueNotifier<Color?>(null);
    return showAlmanacSheet<void>(
      context: context,
      title: l10n.settingsTitle,
      scrollable: false,
      footer: Builder(
        builder: (sheetContext) {
          return AlmanacDoneButton(
            onPressed: () {
              final color = draftAccent.value;
              if (color != null) {
                ProviderScope.containerOf(sheetContext)
                    .read(contextProfilesProvider.notifier)
                    .updateTheme(accentColor: color);
              }
              Navigator.pop(sheetContext);
            },
          );
        },
      ),
      child: SettingsSheet(draftAccent: draftAccent),
    ).whenComplete(draftAccent.dispose);
  }

  @override
  ConsumerState<SettingsSheet> createState() => SettingsSheetState();
}

class SettingsSheetState extends ConsumerState<SettingsSheet> {
  var _segment = SettingsSegment.profile;

  void _selectSegment(SettingsSegment value) {
    widget.onSegmentChanged?.call(value);
    setState(() {
      if (widget.segment == null) {
        _segment = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(
      contextProfilesProvider.select(
        (state) => (
          themeMode: state.active.themeMode,
          seedColor: state.active.seedColor,
          accentColor: state.active.accentColor,
          showGuestCalendar: !state.active.access.canBookOnly,
          canMutateLocalCalendarData:
              state.active.access.canMutateLocalCalendarData,
        ),
      ),
    );
    final segments = SettingsSheet.segmentsFor();
    final segment = widget.segment ?? _segment;
    if (!segments.contains(segment)) {
      const fallback = SettingsSegment.profile;
      if (widget.segment != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onSegmentChanged?.call(fallback);
        });
      } else {
        _segment = fallback;
      }
    }
    final activeSegment = segments.contains(segment)
        ? segment
        : SettingsSegment.profile;

    final l10n = AppLocalizations.of(context);
    final accent = widget.draftAccent?.value ?? theme.accentColor;
    final group = switch (activeSegment) {
      SettingsSegment.profile => const ProfileManagerSheet(embedded: true),
      SettingsSegment.calendar => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsGroup(
            title: l10n.settingsSectionView,
            children: const [
              _WeekGridSettingsSection(),
              _AgendaBoardSettingsSection(),
            ],
          ),
        ],
      ),
      SettingsSegment.time => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsGroup(
            title: l10n.settingsSectionNotifications,
            children: const [_NotificationSettingsSection()],
          ),
          _SettingsGroup(
            title: l10n.settingsSectionPomodoro,
            children: const [_PomodoroSettingsSection()],
          ),
        ],
      ),
      SettingsSegment.data => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsGroup(
            title: '',
            children: [
              _OnboardingHintsTile(onTap: widget.onOpenHintsTour ?? () {}),
              _ThemeSection(
                accentColor: accent,
                onAccentChanged: (color) {
                  widget.draftAccent?.value = color;
                  setState(() {});
                },
              ),
              const _LocaleSection(),
            ],
          ),
          _SettingsGroup(
            title: l10n.settingsSectionShare,
            children: [
              const _ExportSection(),
              if (theme.showGuestCalendar) const _GuestCalendarSection(),
            ],
          ),
          _SettingsGroup(
            title: l10n.settingsSectionAbout,
            children: const [_GithubProfileTile()],
          ),
          if (theme.canMutateLocalCalendarData)
            _SettingsGroup(
              title: l10n.settingsSectionDanger,
              children: const [_CalendarDataSection()],
            ),
        ],
      ),
    };

    final preview = buildAlmanacTheme(
      seedColor: theme.seedColor,
      brightness: Theme.of(context).brightness,
      accentColor: accent,
    );

    final fillsGrid = activeSegment == SettingsSegment.profile;
    const embeddedPad = EdgeInsets.fromLTRB(
      AlmanacSpacing.sm,
      AlmanacSpacing.sm,
      AlmanacSpacing.sm,
      AlmanacSpacing.md,
    );
    final body = fillsGrid
        ? (widget.embedded
              ? Padding(padding: embeddedPad, child: group)
              : group)
        : AlmanacSheetPrimaryScroll(
            slivers: [
              SliverPadding(
                padding: widget.embedded ? embeddedPad : EdgeInsets.zero,
                sliver: SliverToBoxAdapter(child: group),
              ),
            ],
          );

    final content = widget.embedded
        ? body
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsSegmentBar(
                values: segments,
                selected: activeSegment,
                onChanged: _selectSegment,
              ),
              const SizedBox(height: AlmanacSpacing.md),
              Expanded(child: body),
            ],
          );

    return Theme(
      data: AlmanacSettingsType.apply(preview),
      child: AlmanacSettingsType.wrap(child: content),
    );
  }
}
