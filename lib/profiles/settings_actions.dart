part of 'settings_sheet.dart';

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AlmanacSpacing.sm),
      child: RepaintBoundary(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(
                  left: AlmanacSpacing.xxs,
                  bottom: AlmanacSpacing.xs,
                ),
                child: Text(
                  title,
                  style: AlmanacSettingsType.sectionTitle(context),
                ),
              ),
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: AlmanacSpacing.xs),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _GithubProfileTile extends StatelessWidget {
  const _GithubProfileTile();

  static final _profileUri = Uri.parse('https://github.com/Discrutans');

  Future<void> _open(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final opened = await AlmanacOpenUrl.open(_profileUri);
    if (opened || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: _profileUri.toString()));
    if (!context.mounted) return;
    AlmanacFeedback.showInfo(context, l10n.githubProfileCopied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlmanacCard(
      elevated: false,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.code_outlined),
        title: Text(l10n.githubProfileName),
        subtitle: Text(l10n.githubProfileHint),
        trailing: const Icon(Icons.open_in_new_rounded),
        onTap: () => unawaited(_open(context)),
      ),
    );
  }
}

class _CalendarDataSection extends ConsumerWidget {
  const _CalendarDataSection();

  Future<void> _fillCalendar(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.testCalendarFillTitle,
      message: l10n.testCalendarFillConfirm,
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.testCalendarFillTitle,
    );
    if (confirmed != true || !context.mounted) return;

    final profileId = ref.read(activeProfileIdProvider);
    final store = ref.read(localDataStoreProvider);
    store.applyTestCalendarFill(profileId);

    ref.read(schedulesVersionProvider.notifier).state++;
    ref.read(savingsGoalsVersionProvider.notifier).state++;
    ref.read(calendarEventsProvider.notifier).reload();

    if (!context.mounted) return;
    AlmanacFeedback.showSuccess(
      context,
      l10n.testCalendarFillDone(
        TestCalendarFill.personalEvents(profileId).length,
        TestCalendarFill.schedules(profileId).length,
        TestCalendarFill.savingsGoals(profileId).length,
      ),
    );
  }

  Future<void> _clearCalendar(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.clearCalendarTitle,
      message: l10n.clearCalendarConfirm,
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.clearCalendarTitle,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;

    ref.read(localDataStoreProvider).clearCalendarData();
    ref.read(calendarEventsProvider.notifier).reload();
    if (context.mounted) {
      AlmanacFeedback.showSuccess(context, l10n.clearCalendarDone);
    }
  }

  Future<void> _deleteCloudAccount(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final cloud = ref.read(spaceCloudProvider);
    if (cloud.currentUserId == null) {
      AlmanacFeedback.showError(context, l10n.cloudAccountDeleteUnavailable);
      return;
    }
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.cloudAccountDeleteTitle,
      message: l10n.cloudAccountDeleteConfirm,
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.cloudAccountDeleteTitle,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    final spaceIds = [
      for (final profile in ref.read(contextProfilesProvider).profiles)
        if (profile.kind != ProfileKind.personal) profile.id,
    ];
    try {
      await cloud.deleteCloudAccount(spaceIds: spaceIds);
      await ref.read(entitlementControllerProvider).refreshFromCloud();
      bumpFirebaseCloud(ref);
      if (!context.mounted) return;
      AlmanacFeedback.showSuccess(context, l10n.cloudAccountDeleteDone);
    } catch (_) {
      if (!context.mounted) return;
      AlmanacFeedback.showError(context, l10n.cloudAccountDeleteFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.watch(firebaseCloudRevisionProvider);
    final cloudReady = isRemoteSpaceCloudReady();

    return AlmanacCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (kDebugMode) ...[
            _TestFillExpansion(onFill: () => _fillCalendar(context, ref)),
            const SizedBox(height: AlmanacSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AlmanacSpacing.sm),
          ],
          OutlinedButton.icon(
            onPressed: () => _clearCalendar(context, ref),
            icon: const Icon(Icons.delete_sweep_outlined),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            label: Text(l10n.clearCalendarTitle),
          ),
          if (cloudReady) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            OutlinedButton.icon(
              onPressed: () => unawaited(_deleteCloudAccount(context, ref)),
              icon: const Icon(Icons.cloud_off_outlined),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              label: Text(l10n.cloudAccountDeleteTitle),
            ),
          ],
        ],
      ),
    );
  }
}

class _TestFillExpansion extends StatefulWidget {
  const _TestFillExpansion({required this.onFill});

  final VoidCallback onFill;

  @override
  State<_TestFillExpansion> createState() => _TestFillExpansionState();
}

class _TestFillExpansionState extends State<_TestFillExpansion> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(top: AlmanacSpacing.xs),
      title: Text(
        l10n.testCalendarFillTitle,
        style: AlmanacSettingsType.cardTitle(context),
      ),
      subtitle: Text(
        l10n.testCalendarFillHint,
        style: AlmanacSettingsType.hint(context),
      ),
      onExpansionChanged: (value) => setState(() => _expanded = value),
      children: [
        if (_expanded) ...[
          Text(
            l10n.testCalendarFillCatalogLabel,
            style: AlmanacSettingsType.fieldLabel(context),
          ),
          const SizedBox(height: AlmanacSpacing.xs),
          const TestCalendarFillCatalogList(),
          const SizedBox(height: AlmanacSpacing.sm),
          OutlinedButton.icon(
            onPressed: widget.onFill,
            icon: const Icon(Icons.science_outlined),
            label: Text(l10n.testCalendarFillTitle),
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          const _TestProfileInterfaceButton(),
        ],
      ],
    );
  }
}

class _TestProfileInterfaceButton extends ConsumerWidget {
  const _TestProfileInterfaceButton();

  static const _previews = <ProfileAccess>[
    ProfileAccess(ProfileKind.personal, ProfileRole.owner),
    ProfileAccess(ProfileKind.collaborative, ProfileRole.owner),
    ProfileAccess(ProfileKind.collaborative, ProfileRole.member),
    ProfileAccess(ProfileKind.booking, ProfileRole.owner),
    ProfileAccess(ProfileKind.booking, ProfileRole.member),
  ];

  Future<void> _openPicker(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final selected = await showAlmanacSheet<ProfileAccess>(
      context: context,
      placement: AlmanacSheetPlacement.bottom,
      title: l10n.testProfileInterfaceTitle,
      size: AlmanacPanelSize.hug,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.testProfileInterfaceHint,
            style: AlmanacSettingsType.hint(context),
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          for (final access in _previews)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(_iconFor(access)),
              title: Text(l10n.profileKindChip(access.kind, access.role)),
              onTap: () => Navigator.pop(context, access),
            ),
        ],
      ),
    );
    if (selected == null || !context.mounted) return;
    ref.read(profileAccessOverrideProvider.notifier).state = selected;
    ref.read(calendarEventsProvider.notifier).reload();
    if (!context.mounted) return;
    Navigator.of(context).pop();
  }

  static IconData _iconFor(ProfileAccess access) {
    return switch (access.kind) {
      ProfileKind.personal => Icons.phone_android_outlined,
      ProfileKind.collaborative => Icons.groups_outlined,
      ProfileKind.booking => Icons.event_available_outlined,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final override = ref.watch(profileAccessOverrideProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.tonalIcon(
          onPressed: () => _openPicker(context, ref),
          icon: const Icon(Icons.switch_account_outlined),
          label: Text(
            override == null
                ? l10n.testProfileInterfaceTitle
                : l10n.testProfileInterfaceActive(
                    l10n.profileKindChip(override.kind, override.role),
                  ),
          ),
        ),
        if (override != null) ...[
          const SizedBox(height: AlmanacSpacing.xs),
          TextButton(
            onPressed: () {
              ref.read(profileAccessOverrideProvider.notifier).state = null;
              ref.read(calendarEventsProvider.notifier).reload();
            },
            child: Text(l10n.testProfileInterfaceReset),
          ),
        ],
      ],
    );
  }
}
