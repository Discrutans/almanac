part of 'settings_sheet.dart';

class _OnboardingHintsTile extends StatelessWidget {
  const _OnboardingHintsTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlmanacCard(
      elevated: false,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.help_outline),
        title: Text(l10n.onboardingHintsSettingsTile),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _LocaleSection extends ConsumerWidget {
  const _LocaleSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(appLocaleProvider);
    final notifier = ref.read(appLocaleProvider.notifier);

    return AlmanacCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.languageSection,
            style: AlmanacSettingsType.cardTitle(context),
          ),
          AlmanacGap.xs,
          AlmanacSegmentedBar<String>(
            values: const ['ru', 'en'],
            selected: locale.languageCode,
            onChanged: notifier.setLanguageCode,
            labelOf: (value) =>
                value == 'ru' ? l10n.languageRu : l10n.languageEn,
          ),
        ],
      ),
    );
  }
}

class _ExportSection extends ConsumerWidget {
  const _ExportSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hasEvents = ref.watch(hasVisibleCalendarEventsProvider);

    return AlmanacCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.shareCalendarAction,
            style: AlmanacSettingsType.cardTitle(context),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
          OutlinedButton.icon(
            onPressed: !hasEvents
                ? null
                : () => shareVisibleEventsAsIcs(
                    context: context,
                    events: ref.read(filteredCalendarEventsProvider),
                    calendarName: ref
                        .read(calendarNavigationProvider)
                        .headerTitle(l10n),
                  ),
            icon: const Icon(Icons.ios_share_outlined),
            label: Text(l10n.exportIcsAction),
          ),
        ],
      ),
    );
  }
}

/// Проверено 2026-11-03: не менять без явного запроса.
class _NotificationSettingsSection extends ConsumerWidget {
  const _NotificationSettingsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.watch(platformSettingsRevisionProvider);
    final profile = ref.watch(contextProfilesProvider).active;
    final store = ref.read(localDataStoreProvider);
    final platformConfig = store.platformConfigRepository.getOrCreateConfig(
      profileId: profile.id,
    );
    final reminders = EventReminderService.instance;
    final hint = AlmanacSettingsType.hint(context);

    return AlmanacCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AlmanacSwitchTile(
            dense: true,
            value: platformConfig.notificationsEnabled,
            onChanged: (value) {
              store.platformConfigRepository.updateSyncPreferences(
                profileId: profile.id,
                notificationsEnabled: value,
              );
              ref.read(platformSettingsRevisionProvider.notifier).state++;
              ref.read(calendarEventsProvider.notifier).reload();
            },
            title: Text(l10n.notificationsMasterLabel),
            subtitle: Text(
              l10n.notificationsMasterHint(profile.name),
              style: hint,
            ),
          ),
          Text(
            l10n.notificationsStatus(
              nativeReady: reminders.isNativeReady,
              scheduled: reminders.scheduledCount,
            ),
            style: hint,
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          AlmanacReminderOffsetTile(
            minutesBefore: store.defaultReminderMinutes,
            enabled: platformConfig.notificationsEnabled,
            onChanged: (value) {
              store.setDefaultReminderMinutes(value);
              ref.read(platformSettingsRevisionProvider.notifier).state++;
            },
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          OutlinedButton.icon(
            onPressed: () async {
              await EventReminderService.instance.initialize();
              final shown = await EventReminderService.instance.showInstant(
                title: l10n.notificationsTestTitle,
                body: l10n.notificationsTestBody,
              );
              if (!context.mounted) return;
              if (shown) {
                AlmanacFeedback.showSuccess(
                  context,
                  l10n.notificationsTestBody,
                );
              } else {
                AlmanacFeedback.showError(
                  context,
                  EventReminderService.instance.lastError ??
                      l10n.notificationsTestFailed,
                );
              }
            },
            icon: const Icon(Icons.notifications_outlined),
            label: Text(l10n.notificationsTestAction),
          ),
        ],
      ),
    );
  }
}

class _PomodoroSettingsSection extends ConsumerWidget {
  const _PomodoroSettingsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.watch(platformSettingsRevisionProvider);
    final store = ref.read(localDataStoreProvider);
    return AlmanacCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.pomodoroSettingsHint,
            style: AlmanacSettingsType.hint(context),
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          _PomodoroDurationTile(
            icon: Icons.timer_outlined,
            title: l10n.pomodoroWorkMinutesLabel,
            minutes: store.defaultPomodoroWorkMinutes,
            onChanged: (value) {
              store.setDefaultPomodoroMinutes(workMinutes: value);
              ref.read(platformSettingsRevisionProvider.notifier).state++;
            },
          ),
          AlmanacGap.xxs,
          _PomodoroDurationTile(
            icon: Icons.coffee_outlined,
            title: l10n.pomodoroBreakMinutesLabel,
            minutes: store.defaultPomodoroBreakMinutes,
            onChanged: (value) {
              store.setDefaultPomodoroMinutes(breakMinutes: value);
              ref.read(platformSettingsRevisionProvider.notifier).state++;
            },
          ),
        ],
      ),
    );
  }
}

class _PomodoroDurationTile extends StatelessWidget {
  const _PomodoroDurationTile({
    required this.icon,
    required this.title,
    required this.minutes,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final highlight = context.profileHighlight;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: highlight.accentEnd),
      title: Text(title),
      subtitle: Text(
        l10n.pomodoroDurationSummary(minutes),
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: highlight.accentEnd),
      ),
      trailing: const Icon(Icons.schedule_outlined),
      onTap: () async {
        final picked = await showAlmanacHmDurationPicker(
          context: context,
          title: title,
          initialMinutes: minutes,
          maxHours: EventPomodoroState.maxMinutes ~/ 60,
          maxTotalMinutes: EventPomodoroState.maxMinutes,
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}

class _WeekGridSettingsSection extends ConsumerWidget {
  const _WeekGridSettingsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.watch(weekGridPrefsRevisionProvider);
    final store = ref.read(localDataStoreProvider);
    return AlmanacCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.weekVisibleDaysLabel,
            style: AlmanacSettingsType.cardTitle(context),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
          Text(
            l10n.weekVisibleDaysHint,
            style: AlmanacSettingsType.hint(context),
          ),
          AlmanacGap.sm,
          AlmanacSegmentedBar<int>(
            values: const [7, 3],
            selected: store.weekVisibleDays == 3 ? 3 : 7,
            onChanged: (value) {
              store.setWeekVisibleDays(value);
              ref.read(weekGridPrefsRevisionProvider.notifier).state++;
            },
            labelOf: (value) => value == 3
                ? l10n.weekVisibleDaysCompact
                : l10n.weekVisibleDaysWeek,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                ref
                    .read(weekHourZoomLevelProvider.notifier)
                    .setValue(kWeekHourZoomLevelDefault);
              },
              child: Text(l10n.resetWeekHourZoom),
            ),
          ),
        ],
      ),
    );
  }
}

class _AgendaBoardSettingsSection extends ConsumerWidget {
  const _AgendaBoardSettingsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.watch(weekGridPrefsRevisionProvider);
    final store = ref.read(localDataStoreProvider);
    return AlmanacCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.agendaViewModeLabel,
            style: AlmanacSettingsType.cardTitle(context),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
          Text(
            l10n.agendaViewModeHint,
            style: AlmanacSettingsType.hint(context),
          ),
          AlmanacGap.sm,
          AlmanacSegmentedBar<bool>(
            values: const [false, true],
            selected: store.agendaBoard,
            onChanged: (value) {
              store.setAgendaBoard(value);
              ref.read(weekGridPrefsRevisionProvider.notifier).state++;
            },
            labelOf: (value) =>
                value ? l10n.agendaViewBoard : l10n.agendaViewList,
          ),
        ],
      ),
    );
  }
}
