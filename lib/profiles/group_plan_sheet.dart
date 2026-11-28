import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_features.dart';
import '../cloud/firebase_bootstrap.dart';
import '../cloud/google_sign_in_errors.dart';
import '../cloud/space_invite.dart';
import '../cloud/space_quota.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/almanac_tokens.dart';
import '../core/ui/almanac_buttons.dart';
import '../core/ui/almanac_feedback.dart';
import '../core/ui/almanac_form_panel.dart';
import '../core/ui/almanac_link_text.dart';
import '../core/ui/almanac_sheets.dart';
import '../platform/group_plan_types.dart';
import '../state/app_providers.dart';

class GroupPlanCreateSheet {
  GroupPlanCreateSheet._();

  static Future<void> show(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      title: l10n.groupPlanCatalogTitle,
      builder: (context) => const _GroupPlanCreateBody(),
    );
  }
}

class GroupPlanVoteSheet {
  GroupPlanVoteSheet._();

  static Future<void> show(BuildContext context, {required String token}) {
    final l10n = AppLocalizations.of(context);
    return showAlmanacSheet<void>(
      context: context,
      title: l10n.groupPlanVoteTitle,
      builder: (context) => _GroupPlanVoteBody(token: token),
    );
  }
}

class _GroupPlanCreateBody extends ConsumerStatefulWidget {
  const _GroupPlanCreateBody();

  @override
  ConsumerState<_GroupPlanCreateBody> createState() =>
      _GroupPlanCreateBodyState();
}

class _GroupPlanCreateBodyState extends ConsumerState<_GroupPlanCreateBody> {
  final _title = TextEditingController();
  var _busy = false;
  String? _link;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    if (!canUseCloudFeature(
      CloudFeature.createGroupPlan,
      remoteReady: isRemoteSpaceCloudReady(),
    )) {
      AlmanacFeedback.showError(context, l10n.spaceCloudUnavailable);
      return;
    }
    setState(() => _busy = true);
    try {
      final profile = ref.read(contextProfilesProvider).active;
      final now = DateTime.now().toLocal();
      final base = DateTime(now.year, now.month, now.day + 1, 18);
      final plan = await ref
          .read(spaceCloudProvider)
          .createGroupPlan(
            spaceId: profile.id,
            title: _title.text.trim().isEmpty
                ? l10n.groupPlanCatalogTitle
                : _title.text.trim(),
            slots: [
              PlanSlot(
                id: 's1',
                start: base,
                end: base.add(const Duration(hours: 1)),
              ),
              PlanSlot(
                id: 's2',
                start: base.add(const Duration(days: 1)),
                end: base.add(const Duration(days: 1, hours: 1)),
              ),
              PlanSlot(
                id: 's3',
                start: base.add(const Duration(days: 2)),
                end: base.add(const Duration(days: 2, hours: 1)),
              ),
            ],
          );
      final link = encodeGroupPlanLink(plan.token);
      await Clipboard.setData(ClipboardData(text: link));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _link = link;
      });
      AlmanacFeedback.showSuccess(context, l10n.groupPlanLinkCopied);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (isSpaceQuotaError(error)) {
        ref.read(spaceQuotaNoticeProvider.notifier).state = true;
        AlmanacFeedback.showError(context, l10n.spaceCloudFull);
        return;
      }
      if (isSpaceSubscriptionError(error)) {
        AlmanacFeedback.showError(context, l10n.cloudNeedsSubscription);
        return;
      }
      final google = classifyGoogleSignInError(error);
      if (google == GoogleOwnerSignInIssue.canceled) {
        AlmanacFeedback.showInfo(context, l10n.googleSignInCanceled);
        return;
      }
      if (google != null) {
        AlmanacFeedback.showError(
          context,
          googleOwnerSignInMessage(l10n, google),
        );
        return;
      }
      AlmanacFeedback.showError(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: context.almanacColors.muted);
    if (_link != null) {
      return AlmanacFormPanel(
        actions: AlmanacDoneButton(onPressed: () => Navigator.pop(context)),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.groupPlanCatalogHint, style: muted),
            const SizedBox(height: AlmanacSpacing.md),
            AlmanacLinkText(_link!),
          ],
        ),
      );
    }
    return AlmanacFormPanel(
      actions: _busy
          ? const SizedBox(
              height: AlmanacSizes.buttonHeight,
              child: Center(child: CircularProgressIndicator()),
            )
          : FilledButton(
              onPressed: _create,
              child: Text(l10n.groupPlanCreateAction),
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.groupPlanCatalogHint, style: muted),
          const SizedBox(height: AlmanacSpacing.md),
          TextField(
            controller: _title,
            decoration: InputDecoration(labelText: l10n.title),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _create(),
          ),
        ],
      ),
    );
  }
}

class _GroupPlanVoteBody extends ConsumerStatefulWidget {
  const _GroupPlanVoteBody({required this.token});

  final String token;

  @override
  ConsumerState<_GroupPlanVoteBody> createState() => _GroupPlanVoteBodyState();
}

class _GroupPlanVoteBodyState extends ConsumerState<_GroupPlanVoteBody> {
  final _name = TextEditingController();
  final _picked = <String>{};
  GroupPlan? _plan;
  var _loading = true;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!isRemoteSpaceCloudReady()) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      await ref.read(spaceCloudProvider).signInSubscriber();
      final plan = await ref
          .read(spaceCloudProvider)
          .getPlanByToken(widget.token);
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _vote() async {
    if (_busy || _plan == null || _picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(spaceCloudProvider)
          .castVote(
            token: widget.token,
            participantName: _name.text.trim(),
            slotIds: _picked.toList(),
          );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      AlmanacFeedback.showError(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(AlmanacSpacing.lg),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final plan = _plan;
    if (plan == null) {
      return AlmanacFormPanel(
        actions: AlmanacDoneButton(onPressed: () => Navigator.pop(context)),
        body: Text(l10n.groupPlanNotFound(widget.token)),
      );
    }
    return AlmanacFormPanel(
      actions: FilledButton(
        onPressed: _busy ? null : _vote,
        child: Text(l10n.groupPlanSubmitVote),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(plan.title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AlmanacSpacing.md),
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: l10n.groupPlanYourName),
          ),
          const SizedBox(height: AlmanacSpacing.sm),
          for (final slot in plan.slots)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _picked.contains(slot.id),
              title: Text(
                '${slot.start.toLocal()} — ${slot.end.toLocal().hour.toString().padLeft(2, '0')}:${slot.end.toLocal().minute.toString().padLeft(2, '0')}',
              ),
              onChanged: (value) {
                setState(() {
                  if (value == true) {
                    _picked.add(slot.id);
                  } else {
                    _picked.remove(slot.id);
                  }
                });
              },
            ),
        ],
      ),
    );
  }
}
