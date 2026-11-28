import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_features.dart';
import '../cloud/firebase_bootstrap.dart';
import '../cloud/space_invite.dart';
import '../cloud/space_types.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_avatar.dart';
import '../core/ui/almanac_buttons.dart';
import '../core/ui/almanac_card.dart';
import '../core/ui/almanac_feedback.dart';
import '../core/ui/almanac_sheets.dart';
import '../data/profiles/profile_kind.dart';
import '../state/app_providers.dart';
import 'settings_typography.dart';
import 'shared_place_guide.dart';
import 'space_booking_setup_sheet.dart';

/// Каталог карточек выбранного пространства: ссылка, участники, услуга/окна.
class WorkspaceCatalog extends ConsumerWidget {
  const WorkspaceCatalog({
    super.key,
    this.showFamily = true,
    this.showCommerce = true,
    this.showHeadings = true,
  });

  final bool showFamily;
  final bool showCommerce;
  final bool showHeadings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(contextProfilesProvider).active;
    final access = ref.watch(activeProfileAccessProvider);
    final family = showFamily && profile.kind != ProfileKind.personal;
    final commerce =
        showCommerce &&
        profile.kind == ProfileKind.booking &&
        access.canCreateBookingSlots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (family) const _FamilySection(),
        if (family && commerce) const SizedBox(height: AlmanacSpacing.md),
        if (commerce)
          _ProfileSection(
            title: showHeadings ? l10n.workspaceCommerceTitle : '',
            child: const _BookingTypesSection(),
          ),
      ],
    );
  }
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AlmanacSpacing.md),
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
          child,
        ],
      ),
    );
  }
}

class _CatalogGrid extends StatelessWidget {
  const _CatalogGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AlmanacSpacing.sm;
        final maxW = constraints.maxWidth;
        final twoCol = maxW.isFinite && maxW >= 480 && children.length > 1;
        if (!twoCol) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: gap),
                children[i],
              ],
            ],
          );
        }
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class _FamilySection extends ConsumerWidget {
  const _FamilySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(contextProfilesProvider).active;
    final access = ref.watch(activeProfileAccessProvider);
    final canInvite =
        access.canShareWorkspaceInvite && profile.kind != ProfileKind.personal;
    final members = ref.watch(spaceMembersProvider(profile.id));

    Widget peopleGrid({required List<Widget> extra}) {
      return _CatalogGrid(children: extra);
    }

    final people = members.when(
      data: (list) {
        if (list.isEmpty) {
          return peopleGrid(
            extra: [_MemberPlaceholderCard(title: l10n.spaceMembersEmpty)],
          );
        }
        return peopleGrid(
          extra: [
            for (final member in list)
              _MemberCard(
                member: member,
                kind: profile.kind,
                canRemove: access.canRemoveMembers,
                showExtraFields: access.canShareWorkspaceInvite,
              ),
          ],
        );
      },
      loading: () =>
          peopleGrid(extra: const [_MemberPlaceholderCard(progress: true)]),
      error: (error, _) =>
          peopleGrid(extra: [_MemberPlaceholderCard(title: error.toString())]),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (access.canConfigureWorkspace &&
            profile.kind == ProfileKind.collaborative)
          const _MembersViewOnlyCard(),
        _ProfileSection(title: l10n.familyMembersTitle, child: people),
        if (canInvite)
          _ProfileSection(
            title: l10n.profileInviteSection,
            child: const _FamilyInviteCard(),
          ),
        if (canInvite)
          _ProfileSection(
            title: l10n.profileJoinFormSection,
            child: const _JoinFieldCard(),
          ),
      ],
    );
  }
}

class _MembersViewOnlyCard extends ConsumerWidget {
  const _MembersViewOnlyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(contextProfilesProvider).active;
    final async = ref.watch(spaceRecordProvider(profile.id));
    return async.when(
      data: (space) {
        if (space == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: AlmanacSpacing.md),
          child: AlmanacCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.spaceViewOnlyTitle),
              subtitle: Text(l10n.spaceViewOnlyHint),
              value: space.membersViewOnly,
              onChanged: (value) async {
                await ref
                    .read(spaceCloudProvider)
                    .setSpaceFlags(space.id, membersViewOnly: value);
                ref.invalidate(spaceRecordProvider(space.id));
              },
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

class _FamilyInviteCard extends ConsumerWidget {
  const _FamilyInviteCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AlmanacCard(
      onTap: () => _copyInvite(context, ref),
      child: Row(
        children: [
          Icon(
            Icons.link_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: AlmanacSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.inviteFamilyAction,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.inviteFamilyHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _copyInvite(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final profile = ref.read(contextProfilesProvider).active;
  final cloud = ref.read(spaceCloudProvider);
  final space = await cloud.spaceById(profile.id);
  if (space == null) {
    if (!context.mounted) return;
    if (profile.kind == ProfileKind.booking) {
      await SharedPlaceGuide.show(
        context,
        role: SharedPlaceRole.owner,
        kind: ProfileKind.booking,
      );
      return;
    }
    await openOrReuseFamily(context, ref);
    return;
  }
  final link = encodeSpaceInvite(
    SpaceInvite(code: space.inviteCode, kind: space.kind, name: space.name),
  );
  await Clipboard.setData(ClipboardData(text: link));
  if (!context.mounted) return;
  AlmanacFeedback.showSuccess(context, l10n.spaceInviteCopied);
}

class _JoinFieldCard extends ConsumerWidget {
  const _JoinFieldCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(contextProfilesProvider).active;
    final access = ref.watch(activeProfileAccessProvider);
    if (!access.canShareWorkspaceInvite) return const SizedBox.shrink();
    final async = ref.watch(spaceRecordProvider(profile.id));
    return async.when(
      data: (space) {
        if (space == null) return const SizedBox.shrink();
        return _JoinExtrasEditor(
          spaceId: space.id,
          nameField: normalizeSpaceJoinFields(space.joinFields).first,
          extras: extraSpaceJoinFields(space.joinFields),
        );
      },
      loading: () => const AlmanacCard(child: LinearProgressIndicator()),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

class _JoinExtrasEditor extends ConsumerStatefulWidget {
  const _JoinExtrasEditor({
    required this.spaceId,
    required this.nameField,
    required this.extras,
  });

  final String spaceId;
  final SpaceJoinField nameField;
  final List<SpaceJoinField> extras;

  @override
  ConsumerState<_JoinExtrasEditor> createState() => _JoinExtrasEditorState();
}

class _JoinExtrasEditorState extends ConsumerState<_JoinExtrasEditor> {
  late List<TextEditingController> _controllers;
  late List<String> _ids;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  void _syncFromWidget() {
    _ids = [for (final field in widget.extras) field.id];
    _controllers = [
      for (final field in widget.extras)
        TextEditingController(text: field.label),
    ];
  }

  @override
  void didUpdateWidget(covariant _JoinExtrasEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.extras == widget.extras) return;
    final oldKeys = oldWidget.extras
        .map((field) => '${field.id}:${field.label}')
        .join('|');
    final nextKeys = widget.extras
        .map((field) => '${field.id}:${field.label}')
        .join('|');
    if (oldKeys == nextKeys) return;
    for (final controller in _controllers) {
      controller.dispose();
    }
    _syncFromWidget();
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final extras = <SpaceJoinField>[];
      for (var i = 0; i < _ids.length; i++) {
        final label = _controllers[i].text.trim();
        if (label.isEmpty) continue;
        extras.add(SpaceJoinField(id: _ids[i], label: label));
      }
      await ref.read(spaceCloudProvider).setJoinFields(widget.spaceId, [
        widget.nameField,
        ...extras,
      ]);
      ref.invalidate(spaceRecordProvider(widget.spaceId));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _add() {
    setState(() {
      _ids.add('extra_${DateTime.now().microsecondsSinceEpoch}');
      _controllers.add(TextEditingController());
    });
  }

  void _remove(int index) {
    setState(() {
      _controllers.removeAt(index).dispose();
      _ids.removeAt(index);
    });
    unawaited(_save());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlmanacCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.spaceJoinExtraFieldsHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          for (var i = 0; i < _controllers.length; i++) ...[
            const SizedBox(height: AlmanacSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _controllers[i],
                    enabled: !_busy,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    onEditingComplete: _save,
                    decoration: InputDecoration(
                      labelText: l10n.spaceJoinExtraFieldLabel,
                      border: InputBorder.none,
                    ),
                  ),
                ),
                AlmanacIconButton(
                  icon: Icons.close,
                  tooltip: l10n.delete,
                  variant: AlmanacIconButtonVariant.ghost,
                  onPressed: _busy ? null : () => _remove(i),
                ),
              ],
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add),
              label: Text(l10n.spaceJoinAddField),
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberCard extends ConsumerWidget {
  const _MemberCard({
    required this.member,
    required this.kind,
    required this.canRemove,
    required this.showExtraFields,
  });

  final SpaceMember member;
  final ProfileKind kind;
  final bool canRemove;
  final bool showExtraFields;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    if (member.role == ProfileRole.owner) {
      AlmanacFeedback.showError(context, l10n.cannotRemoveOwner);
      return;
    }
    final confirmed = await showAlmanacConfirm(
      context: context,
      title: l10n.removeMemberAction,
      message: l10n.removeMemberMessage(member.displayName),
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(spaceCloudProvider)
          .removeMember(spaceId: member.spaceId, memberId: member.id);
      ref.invalidate(spaceMembersProvider(member.spaceId));
      if (!context.mounted) return;
      AlmanacFeedback.showSuccess(context, l10n.memberRemoved);
    } catch (_) {
      if (!context.mounted) return;
      AlmanacFeedback.showError(context, l10n.cannotRemoveOwner);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    const presets = AlmanacBrand.accentPresets;
    final color = presets[member.id.hashCode.abs() % presets.length];
    final showRemove = canRemove && member.role != ProfileRole.owner;
    final space = showExtraFields
        ? ref.watch(spaceRecordProvider(member.spaceId)).valueOrNull
        : null;
    final extras = showExtraFields && space != null
        ? memberExtraVisibleFields(member: member, schema: space.joinFields)
        : const <MapEntry<String, String>>[];
    return AlmanacCard(
      child: Row(
        children: [
          AlmanacProfileAvatar(name: member.displayName, seedColor: color),
          const SizedBox(width: AlmanacSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.displayName,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.profileKindChip(kind, member.role),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                for (final extra in extras) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${extra.key}: ${extra.value}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.almanacColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showRemove)
            AlmanacIconButton(
              icon: Icons.person_remove_outlined,
              tooltip: l10n.removeMemberAction,
              variant: AlmanacIconButtonVariant.ghost,
              iconColor: context.almanacColors.danger,
              onPressed: () => unawaited(_remove(context, ref)),
            ),
        ],
      ),
    );
  }
}

class _MemberPlaceholderCard extends StatelessWidget {
  const _MemberPlaceholderCard({this.title, this.progress = false});

  final String? title;
  final bool progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlmanacCard(
      child: progress
          ? const LinearProgressIndicator()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title ?? l10n.spaceMembersEmpty,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}

class _BookingTypesSection extends ConsumerWidget {
  const _BookingTypesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final access = ref.watch(activeProfileAccessProvider);
    final profileId = ref.watch(activeProfileIdProvider);
    final services = ref.watch(spaceServicesProvider(profileId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (access.canCreateBookingSlots)
          Padding(
            padding: const EdgeInsets.only(bottom: AlmanacSpacing.sm),
            child: AlmanacCard(
              onTap: () {
                if (!canUseCloudFeature(
                  CloudFeature.acceptBooking,
                  remoteReady: isRemoteSpaceCloudReady(),
                )) {
                  AlmanacFeedback.showError(
                    context,
                    l10n.spaceCloudUnavailable,
                  );
                  return;
                }
                final profile = ref.read(contextProfilesProvider).active;
                if (profile.kind == ProfileKind.booking &&
                    profile.role == ProfileRole.owner) {
                  requestBookingSetupWorkspace(ref);
                } else {
                  unawaited(
                    SharedPlaceGuide.show(
                      context,
                      role: SharedPlaceRole.owner,
                      kind: ProfileKind.booking,
                    ),
                  );
                }
              },
              child: Row(
                children: [
                  Icon(Icons.add, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: AlmanacSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.createBookingTypeAction,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.bookingServiceHint,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        services.when(
          data: (items) {
            if (items.isEmpty) {
              return AlmanacCard(
                child: Text(
                  l10n.bookingTypeEmpty,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.almanacColors.muted,
                  ),
                ),
              );
            }
            return _CatalogGrid(
              children: [
                for (final service in items)
                  AlmanacCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          service.title,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: AlmanacSpacing.xxs),
                        Text(
                          l10n.durationMinutes(service.durationMinutes),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => Text(error.toString()),
        ),
      ],
    );
  }
}
