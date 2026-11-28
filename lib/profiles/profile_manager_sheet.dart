import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/profiles/context_profile.dart';
import '../core/localization/app_localizations.dart';
import '../state/app_providers.dart';
import '../core/ui/almanac_sheets.dart';
import '../core/ui/almanac_scroll.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_buttons.dart';
import 'settings_typography.dart';
import 'create_profile_sheet.dart';
import 'owner_cloud_card.dart';
import 'workspace_catalog.dart';
import 'workspace_sync_section.dart';
import '../core/ui/almanac_avatar.dart';
import '../core/ui/almanac_feedback.dart';

/// Управление профилями контекста: создание, переименование, удаление, split-view.
class ProfileManagerSheet extends ConsumerWidget {
  const ProfileManagerSheet({super.key, this.embedded = false});

  final bool embedded;
  static Future<void> show(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      title: l10n.profilesTitle,
      size: AlmanacPanelSize.cover,
      scrollable: false,
      child: const ProfileManagerSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(contextProfilesProvider);
    final notifier = ref.read(contextProfilesProvider.notifier);
    final l10n = AppLocalizations.of(context);
    final canDelete = state.profiles.length > 1;
    final canDisableLastVisible = state.visibleProfileIds.length > 1;
    return AlmanacSheetPrimaryScroll(
      slivers: [
        SliverToBoxAdapter(
          child: _SheetSectionTitle(l10n.profileCalendarsSection),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AlmanacSpacing.sm),
            child: Text(
              state.isSplitView
                  ? l10n.splitViewActive(state.visibleLabel)
                  : l10n.splitViewHint,
              style: AlmanacSettingsType.hint(context),
              softWrap: true,
            ),
          ),
        ),
        SliverList.separated(
          itemCount: state.profiles.length,
          separatorBuilder: (context, index) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final profile = state.profiles[index];
            final isActive = profile.id == state.active.id;
            final isVisible = state.isVisible(profile.id);
            return RepaintBoundary(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AlmanacProfileAvatar(
                      name: profile.name,
                      seedColor: profile.accentColor,
                      isActive: isActive,
                    ),
                    Checkbox(
                      value: isVisible,
                      onChanged: canDisableLastVisible || !isVisible
                          ? (_) => notifier.toggleVisible(profile.id)
                          : null,
                    ),
                  ],
                ),
                title: Text(profile.name),
                subtitle: Text(
                  [
                    l10n.profileKindChip(profile.kind, profile.role),
                    if (isVisible) l10n.inCalendar,
                    if (isActive) l10n.primaryProfile,
                  ].join(' · '),
                ),
                onTap: () => notifier.select(profile.id),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AlmanacIconButton(
                      icon: isActive ? Icons.star : Icons.star_border,
                      tooltip: l10n.makePrimaryTooltip,
                      variant: AlmanacIconButtonVariant.ghost,
                      iconColor: isActive ? profile.accentColor : null,
                      onPressed: isActive
                          ? null
                          : () => notifier.select(profile.id),
                    ),
                    PopupMenuButton<String>(
                      tooltip: l10n.moreActionsTooltip,
                      onSelected: (value) {
                        if (value == 'rename') {
                          unawaited(_renameProfile(context, ref, profile));
                        } else if (value == 'delete') {
                          unawaited(
                            _confirmDelete(context, ref, profile, embedded),
                          );
                        }
                      },
                      itemBuilder: (menuContext) => [
                        PopupMenuItem(
                          value: 'rename',
                          child: Text(l10n.renameTooltip),
                        ),
                        if (canDelete)
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              l10n.deleteTooltip,
                              style: TextStyle(
                                color: context.almanacColors.danger,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AlmanacSpacing.md),
            child: FilledButton.icon(
              onPressed: () => CreateProfileSheet.show(context),
              icon: const Icon(Icons.add),
              label: Text(l10n.createProfile),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AlmanacSpacing.lg),
            child: _SheetSectionTitle(l10n.profileSelectedSection),
          ),
        ),
        const SliverToBoxAdapter(child: _ActiveProfileModeration()),
      ],
    );
  }

  Future<void> _renameProfile(
    BuildContext context,
    WidgetRef ref,
    ContextProfile profile,
  ) async {
    final l10n = AppLocalizations.of(context);
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    final name = await _askProfileName(
      context,
      title: l10n.renameProfile,
      initialValue: profile.name,
    );
    if (name == null) return;
    try {
      ref
          .read(contextProfilesProvider.notifier)
          .rename(id: profile.id, name: name);
    } on ArgumentError catch (e) {
      if (rootContext.mounted) {
        AlmanacFeedback.showError(rootContext, e.message.toString());
      }
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ContextProfile profile,
    bool embedded,
  ) async {
    final l10n = AppLocalizations.of(context);
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    final isShared = profile.kind != ProfileKind.personal;
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.deleteProfileTitle,
      message: isShared
          ? (profile.role == ProfileRole.owner
                ? l10n.deleteSharedSpaceMessage(profile.name)
                : l10n.leaveSharedSpaceMessage(profile.name))
          : l10n.deleteProfileMessage(profile.name),
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    if (isShared) {
      final cloud = ref.read(spaceCloudProvider);
      try {
        if (profile.role == ProfileRole.owner) {
          await cloud.deleteSpace(profile.id);
        } else {
          final uid = cloud.currentUserId;
          if (uid != null) {
            await cloud.removeMember(spaceId: profile.id, memberId: uid);
          }
        }
      } catch (error) {
        if (rootContext.mounted) {
          AlmanacFeedback.showError(rootContext, error.toString());
        }
        return;
      }
      ref.invalidate(spaceMembersProvider(profile.id));
      ref.invalidate(spaceRecordProvider(profile.id));
    }
    final notifier = ref.read(contextProfilesProvider.notifier);
    try {
      notifier.delete(profile.id);
    } on StateError catch (e) {
      if (rootContext.mounted) {
        AlmanacFeedback.showError(rootContext, e.message);
      }
    }
    if (embedded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _closeSheet(context);
    });
  }

  void _closeSheet(BuildContext context) {
    if (!context.mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  Future<String?> _askProfileName(
    BuildContext context, {
    required String title,
    required String initialValue,
  }) async {
    final l10n = AppLocalizations.of(context);
    final result = await showAlmanacPrompt(
      context: context,
      title: title,
      label: l10n.title,
      initialValue: initialValue,
      confirmLabel: l10n.save,
      cancelLabel: l10n.cancel,
    );
    final trimmed = result?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class _SheetSectionTitle extends StatelessWidget {
  const _SheetSectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AlmanacSpacing.xxs,
        bottom: AlmanacSpacing.xs,
      ),
      child: Text(title, style: AlmanacSettingsType.sectionTitle(context)),
    );
  }
}

/// Под выбранным календарём: участники, приглашение, анкета, запись, облако.
class _ActiveProfileModeration extends ConsumerWidget {
  const _ActiveProfileModeration();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(contextProfilesProvider).active;
    if (profile.kind == ProfileKind.personal) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.profilePersonalOnlyThisPhone,
            style: AlmanacSettingsType.hint(context),
          ),
          const SizedBox(height: AlmanacSpacing.md),
          const WorkspaceSyncSection(),
        ],
      );
    }
    final ownsShared = profile.role == ProfileRole.owner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkspaceCatalog(
          showFamily: true,
          showCommerce: profile.kind == ProfileKind.booking,
        ),
        if (ownsShared) ...[
          const SizedBox(height: AlmanacSpacing.md),
          const OwnerCloudCard(),
        ],
      ],
    );
  }
}
